import Foundation

/// Manages the embedded CPython interpreter for running yt-dlp on iOS.
/// Python is initialized lazily on first use and stays alive for the app session.
class PythonBridge {
    static let shared = PythonBridge()

    private var isInitialized = false
    private let queue = DispatchQueue(label: "com.youtubeminus.python", qos: .userInitiated)
    private var dynloadPath: String = ""

    private init() {}

    // MARK: - Initialization

    /// Initialize the Python interpreter. Safe to call multiple times.
    func ensureInitialized() {
        queue.sync {
            guard !isInitialized else { return }
            initializePython()
            isInitialized = true
        }
    }

    private func initializePython() {
        guard let resourcePath = Bundle.main.resourcePath else {
            NSLog("[PythonBridge] ERROR: Could not get bundle resource path")
            return
        }

        let pythonHome = "\(resourcePath)/python"
        let libPath = "\(resourcePath)/python/lib/python3.13"
        // .so files live in Frameworks/PythonDynload/ so sideloaders (Feather, AltStore)
        // find and re-sign them — they always walk Frameworks/ during re-signing.
        let bundlePath = Bundle.main.bundlePath
        dynloadPath = "\(bundlePath)/Frameworks/PythonDynload"
        let packagesPath = "\(resourcePath)/python/packages"

        NSLog("[PythonBridge] Initializing Python...")
        NSLog("[PythonBridge] PYTHONHOME: %@", pythonHome)

        // Use withCString to ensure string buffers stay alive during the C call
        let result = pythonHome.withCString { home in
            libPath.withCString { lib in
                dynloadPath.withCString { dynload in
                    packagesPath.withCString { packages in
                        PythonHelper_Initialize(home, lib, dynload, packages)
                    }
                }
            }
        }

        if result != 0 {
            NSLog("[PythonBridge] ERROR: Python initialization failed with code %d", result)
            return
        }

        if Py_IsInitialized() == 0 {
            NSLog("[PythonBridge] ERROR: Python not initialized after init call")
            return
        }

        NSLog("[PythonBridge] Python initialized, testing with simple print...")
        PyRun_SimpleString("print('[PythonBridge] Python is alive!')")

        // Preload all C extension .dylib files directly into sys.modules.
        // Uses only importlib.util + importlib.machinery (no importlib.abc which changed in 3.12+).
        // Entire script wrapped in try/except with result written to /tmp for extraction diagnostics.
        let preloadScript = """
        try:
            import sys as _sys, os as _os, importlib.util as _ilu, importlib.machinery as _ilm

            _DYNLOAD = '\(dynloadPath)'
            _ok, _fail = 0, []

            if _os.path.isdir(_DYNLOAD):
                for _fname in sorted(_os.listdir(_DYNLOAD)):
                    if not _fname.endswith('.dylib'):
                        continue
                    _modname = _fname.split('.')[0]
                    if _modname in _sys.modules:
                        continue
                    _fpath = _os.path.join(_DYNLOAD, _fname)
                    try:
                        _loader = _ilm.ExtensionFileLoader(_modname, _fpath)
                        _spec   = _ilu.spec_from_file_location(_modname, _fpath, loader=_loader)
                        _mod    = _ilu.module_from_spec(_spec)
                        _sys.modules[_modname] = _mod
                        _spec.loader.exec_module(_mod)
                        _ok += 1
                    except Exception as _e:
                        _sys.modules.pop(_modname, None)
                        _fail.append(f'{_modname}: {_e}')
            else:
                _fail.append(f'dynload dir missing: {_DYNLOAD}')

            _result = f'ok={_ok} fail={len(_fail)} socket={"_socket" in _sys.modules} failures={_fail[:3]}'
            print('[PythonBridge] preload:', _result)
            with open('/tmp/ytminus_preload.txt', 'w') as _pf:
                _pf.write(_result)

        except Exception as _top_e:
            import traceback as _tb2
            _msg = f'PRELOAD CRASHED: {_tb2.format_exc()}'
            print('[PythonBridge]', _msg)
            try:
                with open('/tmp/ytminus_preload.txt', 'w') as _pf:
                    _pf.write(_msg)
            except Exception:
                pass
        """
        let preloadResult = PyRun_SimpleString(preloadScript)
        NSLog("[PythonBridge] Preload script result code: %d", preloadResult)

        // Set SSL certificate path for yt-dlp
        let certPath = "\(packagesPath)/certifi/cacert.pem"
        PyRun_SimpleString("""
        import os
        os.environ['SSL_CERT_FILE'] = '\(certPath)'
        os.environ['REQUESTS_CA_BUNDLE'] = '\(certPath)'
        print('[PythonBridge] SSL cert path set')
        """)

        NSLog("[PythonBridge] Python initialized successfully")

        // Verify yt-dlp is available
        PyRun_SimpleString("""
        try:
            import yt_dlp
            print(f'[PythonBridge] yt-dlp version: {yt_dlp.version.__version__}')
        except ImportError as e:
            print(f'[PythonBridge] ERROR: yt-dlp not found: {e}')
        """)

        // Release the GIL so other threads (GCD worker threads) can acquire it later.
        // After Py_Initialize, the calling thread holds the GIL. We must release it
        // so that PyGILState_Ensure() can be called from any GCD thread.
        PyEval_SaveThread()
        NSLog("[PythonBridge] GIL released, ready for multi-thread use")
    }

    // MARK: - GIL-safe Python execution

    /// Run a Python script string with proper GIL acquisition.
    /// Must only be called after Python is initialized.
    /// Returns the result code from PyRun_SimpleString (0 = success, -1 = exception).
    @discardableResult
    private func runPythonScript(_ script: String) -> Int32 {
        let gilState = PyGILState_Ensure()
        let result = PyRun_SimpleString(script)
        PyGILState_Release(gilState)
        return result
    }

    // MARK: - yt-dlp Extraction

    /// Extract video info using yt-dlp. Returns JSON string with video metadata and streaming URLs.
    func extractVideoInfo(url: String, quality: Int = 1080) async throws -> String {
        ensureInitialized()

        return try await withCheckedThrowingContinuation { continuation in
            queue.async {
                let outputFile = NSTemporaryDirectory() + "ytdlp_result_\(UUID().uuidString).json"
                let errorFile = NSTemporaryDirectory() + "ytdlp_error_\(UUID().uuidString).txt"

                let script = """
                import traceback as _tb

                try:
                    import os as _os, sys as _sys

                    # --- DIAGNOSTICS: written to error file if extraction fails ---
                    _dynload = '\(self.dynloadPath)'
                    _diag_dir_exists = _os.path.isdir(_dynload)
                    _diag_files = _os.listdir(_dynload) if _diag_dir_exists else []
                    _diag_dylib  = [f for f in _diag_files if f.endswith('.dylib')]
                    _diag_so     = [f for f in _diag_files if f.endswith('.so')]
                    _diag_socket = '_socket' in _sys.modules
                    _diag_meta   = [type(x).__name__ for x in _sys.meta_path]
                    try:
                        with open('/tmp/ytminus_preload.txt') as _pf:
                            _diag_preload = _pf.read()
                    except Exception:
                        _diag_preload = 'N/A'

                    import json
                    import socket
                    socket.setdefaulttimeout(30)
                    import yt_dlp

                    ydl_opts = {
                        'quiet': True,
                        'no_warnings': True,
                        'no_color': True,
                        'format': 'bestvideo[height<=\(quality)][ext=mp4]+bestaudio[ext=m4a]/bestvideo[height<=\(quality)]+bestaudio/best[height<=\(quality)]',
                        'skip_download': True,
                        'no_check_certificates': False,
                        'socket_timeout': 30,
                    }
                    with yt_dlp.YoutubeDL(ydl_opts) as ydl:
                        info = ydl.extract_info('\(url.replacingOccurrences(of: "'", with: "\\'"))', download=False)
                        print(f'[PythonBridge] Extracted: {info.get("title", "?")}', flush=True)

                        result = {
                            'id': info.get('id', ''),
                            'title': info.get('title', 'Unknown'),
                            'description': info.get('description'),
                            'duration': info.get('duration'),
                            'channel_id': info.get('channel_id'),
                            'channel': info.get('channel') or info.get('uploader'),
                            'channel_url': info.get('channel_url') or info.get('uploader_url'),
                            'thumbnail': info.get('thumbnail'),
                            'view_count': info.get('view_count'),
                            'upload_date': info.get('upload_date'),
                            'like_count': info.get('like_count'),
                            'categories': info.get('categories'),
                            'tags': info.get('tags'),
                            'formats': [],
                        }

                        if 'requested_formats' in info:
                            for fmt in info['requested_formats']:
                                result['formats'].append({
                                    'url': fmt.get('url'),
                                    'format_id': fmt.get('format_id'),
                                    'ext': fmt.get('ext'),
                                    'height': fmt.get('height'),
                                    'width': fmt.get('width'),
                                    'filesize': fmt.get('filesize') or fmt.get('filesize_approx'),
                                    'vcodec': fmt.get('vcodec', 'none'),
                                    'acodec': fmt.get('acodec', 'none'),
                                    'tbr': fmt.get('tbr'),
                                })
                        elif info.get('url'):
                            result['formats'].append({
                                'url': info.get('url'),
                                'ext': info.get('ext'),
                                'height': info.get('height'),
                                'width': info.get('width'),
                                'filesize': info.get('filesize'),
                                'vcodec': info.get('vcodec', 'none'),
                                'acodec': info.get('acodec', 'none'),
                            })

                        subtitles = info.get('subtitles', {})
                        auto_subs = info.get('automatic_captions', {})
                        result['has_subtitles'] = bool(subtitles.get('en') or auto_subs.get('en'))

                        if auto_subs.get('en'):
                            for sub in auto_subs['en']:
                                if sub.get('ext') == 'vtt':
                                    result['subtitle_url'] = sub.get('url')
                                    break

                        with open('\(outputFile)', 'w') as f:
                            json.dump(result, f)

                except BaseException as e:
                    err_msg = f'{type(e).__name__}: {e}\\n{_tb.format_exc()}'
                    try:
                        err_msg += (
                            f'\\n\\n--- DIAGNOSTICS ---'
                            f'\\ndynload: {_dynload}'
                            f'\\ndir_exists: {_diag_dir_exists}'
                            f'\\ndylib_count: {len(_diag_dylib)}, so_count: {len(_diag_so)}'
                            f'\\ndylib_sample: {_diag_dylib[:3]}'
                            f'\\n_socket_in_sys_modules: {_diag_socket}'
                            f'\\nmeta_path: {_diag_meta}'
                            f'\\npreload_result: {_diag_preload}'
                        )
                    except Exception:
                        pass
                    print(f'[PythonBridge] ERROR: {err_msg}', flush=True)
                    with open('\(errorFile)', 'w') as f:
                        f.write(err_msg)
                """

                let pyResult = self.runPythonScript(script)

                // If PyRun_SimpleString itself failed (e.g. syntax error before try/except)
                if pyResult != 0 {
                    NSLog("[PythonBridge] PyRun_SimpleString returned error code %d", pyResult)
                    // Try to capture the Python exception
                    let diagScript = """
                    import sys
                    err = sys.last_value if hasattr(sys, 'last_value') else None
                    if err:
                        with open('\(errorFile)', 'w') as f:
                            f.write(f'Python error: {type(err).__name__}: {err}')
                    else:
                        with open('\(errorFile)', 'w') as f:
                            f.write('Python script failed with no exception info')
                    """
                    self.runPythonScript(diagScript)
                }

                // Check for result
                if let resultData = FileManager.default.contents(atPath: outputFile),
                   let resultString = String(data: resultData, encoding: .utf8) {
                    try? FileManager.default.removeItem(atPath: outputFile)
                    try? FileManager.default.removeItem(atPath: errorFile)
                    continuation.resume(returning: resultString)
                } else if let errorData = FileManager.default.contents(atPath: errorFile),
                          let errorString = String(data: errorData, encoding: .utf8) {
                    try? FileManager.default.removeItem(atPath: outputFile)
                    try? FileManager.default.removeItem(atPath: errorFile)
                    continuation.resume(throwing: PythonBridgeError.extractionFailed(errorString))
                } else {
                    try? FileManager.default.removeItem(atPath: outputFile)
                    try? FileManager.default.removeItem(atPath: errorFile)
                    continuation.resume(throwing: PythonBridgeError.extractionFailed("Unknown error - no output from yt-dlp"))
                }
            }
        }
    }

    /// Extract playlist info using yt-dlp. Returns JSON string with playlist metadata.
    func extractPlaylistInfo(url: String) async throws -> String {
        ensureInitialized()

        return try await withCheckedThrowingContinuation { continuation in
            queue.async {
                let outputFile = NSTemporaryDirectory() + "ytdlp_playlist_\(UUID().uuidString).json"
                let errorFile = NSTemporaryDirectory() + "ytdlp_playlist_error_\(UUID().uuidString).txt"

                let script = """
                import traceback as _tb

                try:
                    import json
                    import yt_dlp

                    ydl_opts = {
                        'quiet': True,
                        'no_warnings': True,
                        'no_color': True,
                        'extract_flat': True,
                        'skip_download': True,
                        'socket_timeout': 30,
                    }
                    with yt_dlp.YoutubeDL(ydl_opts) as ydl:
                        info = ydl.extract_info('\(url.replacingOccurrences(of: "'", with: "\\'"))', download=False)

                        entries = []
                        for entry in (info.get('entries') or []):
                            entries.append({
                                'id': entry.get('id', ''),
                                'title': entry.get('title', 'Unknown'),
                                'duration': entry.get('duration'),
                                'channel_id': entry.get('channel_id'),
                                'channel': entry.get('channel') or entry.get('uploader'),
                                'thumbnail': entry.get('thumbnail') or entry.get('thumbnails', [{}])[-1].get('url'),
                                'url': entry.get('url', ''),
                            })

                        result = {
                            'id': info.get('id', ''),
                            'title': info.get('title', 'Unknown Playlist'),
                            'channel': info.get('channel') or info.get('uploader'),
                            'channel_id': info.get('channel_id'),
                            'entries': entries,
                            'playlist_count': info.get('playlist_count') or len(entries),
                        }

                        with open('\(outputFile)', 'w') as f:
                            json.dump(result, f)

                except BaseException as e:
                    err_msg = f'{type(e).__name__}: {e}\\n{_tb.format_exc()}'
                    try:
                        err_msg += (
                            f'\\n\\n--- DIAGNOSTICS ---'
                            f'\\ndynload: {_dynload}'
                            f'\\ndir_exists: {_diag_dir_exists}'
                            f'\\ndylib_count: {len(_diag_dylib)}, so_count: {len(_diag_so)}'
                            f'\\ndylib_sample: {_diag_dylib[:3]}'
                            f'\\n_socket_in_sys_modules: {_diag_socket}'
                            f'\\nmeta_path: {_diag_meta}'
                            f'\\npreload_result: {_diag_preload}'
                        )
                    except Exception:
                        pass
                    print(f'[PythonBridge] ERROR: {err_msg}', flush=True)
                    with open('\(errorFile)', 'w') as f:
                        f.write(err_msg)
                """

                let pyResult = self.runPythonScript(script)
                if pyResult != 0 {
                    NSLog("[PythonBridge] PyRun_SimpleString returned error code %d", pyResult)
                    let diagScript = """
                    import sys
                    err = sys.last_value if hasattr(sys, 'last_value') else None
                    if err:
                        with open('\(errorFile)', 'w') as f:
                            f.write(f'Python error: {type(err).__name__}: {err}')
                    else:
                        with open('\(errorFile)', 'w') as f:
                            f.write('Python script failed with no exception info')
                    """
                    self.runPythonScript(diagScript)
                }

                if let resultData = FileManager.default.contents(atPath: outputFile),
                   let resultString = String(data: resultData, encoding: .utf8) {
                    try? FileManager.default.removeItem(atPath: outputFile)
                    try? FileManager.default.removeItem(atPath: errorFile)
                    continuation.resume(returning: resultString)
                } else if let errorData = FileManager.default.contents(atPath: errorFile),
                          let errorString = String(data: errorData, encoding: .utf8) {
                    try? FileManager.default.removeItem(atPath: outputFile)
                    try? FileManager.default.removeItem(atPath: errorFile)
                    continuation.resume(throwing: PythonBridgeError.extractionFailed(errorString))
                } else {
                    try? FileManager.default.removeItem(atPath: outputFile)
                    try? FileManager.default.removeItem(atPath: errorFile)
                    continuation.resume(throwing: PythonBridgeError.extractionFailed("Unknown error"))
                }
            }
        }
    }
}

// MARK: - Errors

enum PythonBridgeError: LocalizedError {
    case notInitialized
    case extractionFailed(String)

    var errorDescription: String? {
        switch self {
        case .notInitialized: return "Python interpreter not initialized"
        case .extractionFailed(let msg): return "yt-dlp extraction failed: \(msg)"
        }
    }
}
