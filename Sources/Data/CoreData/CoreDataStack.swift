import CoreData
import CloudKit

/// CoreData stack supporting optional iCloud private sync via NSPersistentCloudKitContainer
final class CoreDataStack: ObservableObject {
    static let shared = CoreDataStack()

    @Published var isiCloudSyncEnabled = false {
        didSet {
            UserDefaults.standard.set(isiCloudSyncEnabled, forKey: "storage.icloud_sync_enabled")
            reconfigureContainer()
        }
    }

    private(set) lazy var persistentContainer: NSPersistentContainer = {
        createContainer(cloudSync: isiCloudSyncEnabled)
    }()

    var viewContext: NSManagedObjectContext {
        persistentContainer.viewContext
    }

    private let storeURL: URL = {
        let storeDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return storeDirectory.appendingPathComponent("HealthArchive.sqlite")
    }()

    private init() {
        self.isiCloudSyncEnabled = UserDefaults.standard.bool(forKey: "storage.icloud_sync_enabled")
        setupContainer()
    }

    private func setupContainer() {
        persistentContainer = createContainer(cloudSync: isiCloudSyncEnabled)
        persistentContainer.loadPersistentStores { [weak self] description, error in
            if let error = error as NSError? {
                // If CloudKit store fails, fall back to local
                if description.cloudKitContainerOptions != nil {
                    Task { @MainActor in
                        self?.isiCloudSyncEnabled = false
                        self?.reconfigureContainer()
                    }
                } else {
                    print("CoreData store load error: \(error.localizedDescription)")
                }
                return
            }
            self?.persistentContainer.viewContext.automaticallyMergesChangesFromParent = true
            self?.persistentContainer.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        }
    }

    private func reconfigureContainer() {
        persistentContainer = createContainer(cloudSync: isiCloudSyncEnabled)
        persistentContainer.loadPersistentStores { [weak self] _, error in
            if let error = error {
                print("CoreData reconfigure error: \(error.localizedDescription)")
            }
            self?.persistentContainer.viewContext.automaticallyMergesChangesFromParent = true
            self?.persistentContainer.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        }
    }

    private func createContainer(cloudSync: Bool) -> NSPersistentContainer {
        guard let modelURL = Bundle.main.url(forResource: "HealthArchive", withExtension: "momd"),
              let model = NSManagedObjectModel(contentsOf: modelURL) else {
            fatalError("Failed to load CoreData model")
        }

        let container: NSPersistentContainer

        if cloudSync {
            let description = NSPersistentStoreDescription(url: storeURL)
            description.cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(
                containerIdentifier: "iCloud.com.healtharchive"
            )
            description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
            description.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)

            container = NSPersistentCloudKitContainer(name: "HealthArchive", managedObjectModel: model)
            container.persistentStoreDescriptions = [description]
        } else {
            container = NSPersistentContainer(name: "HealthArchive", managedObjectModel: model)
            container.persistentStoreDescriptions.first?.url = storeURL
        }

        return container
    }

    // MARK: - Save

    func save() async throws {
        let context = viewContext
        guard context.hasChanges else { return }

        try await context.perform {
            try context.save()
        }
    }

    func saveContext() {
        let context = viewContext
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            print("CoreData save error: \(error.localizedDescription)")
        }
    }

    // MARK: - Background Context

    func newBackgroundContext() -> NSManagedObjectContext {
        let context = persistentContainer.newBackgroundContext()
        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        return context
    }
}
