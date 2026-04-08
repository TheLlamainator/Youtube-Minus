#import <Foundation/Foundation.h>
#include <Python/Python.h>

/// Initialize Python with proper PyConfig — done in ObjC to avoid Swift exclusive access issues
int PythonHelper_Initialize(const char *pythonHome, const char *libPath, const char *dynloadPath, const char *packagesPath) {
    PyPreConfig preconfig;
    PyPreConfig_InitIsolatedConfig(&preconfig);
    preconfig.utf8_mode = 1;

    PyStatus status = Py_PreInitialize(&preconfig);
    if (PyStatus_Exception(status)) {
        NSLog(@"[PythonHelper] Pre-initialization failed: %s", status.err_msg ?: "unknown");
        return -1;
    }

    PyConfig config;
    PyConfig_InitIsolatedConfig(&config);
    config.buffered_stdio = 0;
    config.write_bytecode = 0;
    config.install_signal_handlers = 0;

    // Set home
    status = PyConfig_SetBytesString(&config, &config.home, pythonHome);
    if (PyStatus_Exception(status)) {
        NSLog(@"[PythonHelper] Failed to set home: %s", status.err_msg ?: "unknown");
        PyConfig_Clear(&config);
        return -2;
    }

    // Set module search paths
    config.module_search_paths_set = 1;

    const char *paths[] = { libPath, dynloadPath, packagesPath };
    for (int i = 0; i < 3; i++) {
        wchar_t *widePath = Py_DecodeLocale(paths[i], NULL);
        if (widePath) {
            status = PyWideStringList_Append(&config.module_search_paths, widePath);
            PyMem_RawFree(widePath);
            if (PyStatus_Exception(status)) {
                NSLog(@"[PythonHelper] Failed to append path: %s", status.err_msg ?: "unknown");
                PyConfig_Clear(&config);
                return -3;
            }
        }
    }

    status = Py_InitializeFromConfig(&config);
    PyConfig_Clear(&config);

    if (PyStatus_Exception(status)) {
        NSLog(@"[PythonHelper] Initialization failed: %s", status.err_msg ?: "unknown");
        return -4;
    }

    NSLog(@"[PythonHelper] Python initialized successfully");
    return 0;
}
