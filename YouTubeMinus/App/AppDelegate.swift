import UIKit
import BackgroundTasks
import Factory

class AppDelegate: NSObject, UIApplicationDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        setupDatabase()
        setupYTDLP()
        registerBackgroundTasks()
        resumeInterruptedDownloads()

        // Observe app lifecycle for background download management
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appWillEnterForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )

        return true
    }

    private func setupDatabase() {
        do {
            try Container.shared.databaseManager().setup()
        } catch {
            print("Database setup failed: \(error)")
        }
    }

    private func setupYTDLP() {
        do {
            try Container.shared.ytdlpManager().setupBinary()
        } catch {
            print("yt-dlp setup failed: \(error)")
        }
    }

    // MARK: - Background Task Registration

    private func registerBackgroundTasks() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: "com.youtubeminus.download",
            using: nil
        ) { task in
            self.handleBackgroundDownload(task as! BGProcessingTask)
        }
    }

    private func resumeInterruptedDownloads() {
        Task {
            do {
                try await Container.shared.downloadQueue().resumeInterrupted()
            } catch {
                print("Failed to resume interrupted downloads: \(error)")
            }
        }
    }

    // MARK: - App Lifecycle

    @objc private func appDidEnterBackground() {
        let queue = Container.shared.downloadQueue()

        // If there are active or pending downloads, schedule background processing
        if !queue.activeItems.isEmpty || !queue.queuedItems.isEmpty {
            scheduleBackgroundDownload()

            // Request extended background execution time for current downloads
            BackgroundDownloadManager.shared.beginExtendedBackgroundExecution()
        }
    }

    @objc private func appWillEnterForeground() {
        BackgroundDownloadManager.shared.endExtendedBackgroundExecution()

        // Refresh download state and resume any pending
        let queue = Container.shared.downloadQueue()
        queue.refreshState()
        queue.processNext()
    }

    // MARK: - BGProcessingTask

    private func handleBackgroundDownload(_ task: BGProcessingTask) {
        let downloadQueue = Container.shared.downloadQueue()

        task.expirationHandler = {
            downloadQueue.pauseAll()
            task.setTaskCompleted(success: false)
        }

        // Resume downloads in background
        Task {
            do {
                try downloadQueue.resumeInterrupted()
                downloadQueue.processNext()

                // Wait for active downloads to finish or time out
                try await Task.sleep(nanoseconds: 25 * 1_000_000_000) // 25 seconds max

                // Schedule another background task if there are still pending items
                if !downloadQueue.queuedItems.isEmpty {
                    self.scheduleBackgroundDownload()
                }

                task.setTaskCompleted(success: true)
            } catch {
                task.setTaskCompleted(success: false)
            }
        }
    }

    func scheduleBackgroundDownload() {
        let request = BGProcessingTaskRequest(identifier: "com.youtubeminus.download")
        request.requiresNetworkConnectivity = true
        request.requiresExternalPower = false
        request.earliestBeginDate = Date(timeIntervalSinceNow: 60) // 1 minute from now

        do {
            try BGTaskScheduler.shared.submit(request)
            NSLog("[AppDelegate] Scheduled background download task")
        } catch {
            NSLog("[AppDelegate] Failed to schedule background download: %@", error.localizedDescription)
        }
    }
}

// MARK: - Background Download Manager

class BackgroundDownloadManager {
    static let shared = BackgroundDownloadManager()

    private var backgroundTaskId: UIBackgroundTaskIdentifier = .invalid
    private var expirationWorkItem: DispatchWorkItem?

    private init() {}

    /// Request extended background execution time (up to ~30s, sometimes more)
    func beginExtendedBackgroundExecution() {
        guard backgroundTaskId == .invalid else { return }

        backgroundTaskId = UIApplication.shared.beginBackgroundTask(withName: "yt-dlp-download") { [weak self] in
            self?.handleExpiration()
        }

        NSLog("[BackgroundDownloadManager] Extended background execution started (taskId: %d)", backgroundTaskId.rawValue)
    }

    func endExtendedBackgroundExecution() {
        guard backgroundTaskId != .invalid else { return }
        expirationWorkItem?.cancel()
        UIApplication.shared.endBackgroundTask(backgroundTaskId)
        backgroundTaskId = .invalid
        NSLog("[BackgroundDownloadManager] Extended background execution ended")
    }

    private func handleExpiration() {
        NSLog("[BackgroundDownloadManager] Background time expiring, pausing downloads")
        let queue = Container.shared.downloadQueue()
        queue.pauseAll()

        if backgroundTaskId != .invalid {
            UIApplication.shared.endBackgroundTask(backgroundTaskId)
            backgroundTaskId = .invalid
        }
    }
}
