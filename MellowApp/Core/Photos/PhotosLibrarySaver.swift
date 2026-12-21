import Photos

enum PhotosAddAuthorization: String, Sendable, CaseIterable {
    case notDetermined, authorized, denied, restricted
}

enum PhotosSaveError: Error, Equatable, Sendable {
    case notAuthorized(PhotosAddAuthorization)
    case saveFailed(String)
}

/// Narrow add-only boundary for the direct-capture save path. No library reads.
@MainActor
protocol PhotosLibrarySaving: AnyObject {
    var authorization: PhotosAddAuthorization { get }
    func requestAccess() async -> PhotosAddAuthorization
    /// Moves the staging file into the user's library. On success the file is gone from
    /// staging; on failure it is left in place for recovery.
    func save(videoAt url: URL) async throws
}

@MainActor
final class PHPhotosLibrarySaver: PhotosLibrarySaving {
    var authorization: PhotosAddAuthorization {
        Self.map(PHPhotoLibrary.authorizationStatus(for: .addOnly))
    }

    func requestAccess() async -> PhotosAddAuthorization {
        Self.map(await PHPhotoLibrary.requestAuthorization(for: .addOnly))
    }

    func save(videoAt url: URL) async throws {
        let status = authorization
        guard status == .authorized else { throw PhotosSaveError.notAuthorized(status) }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let options = PHAssetResourceCreationOptions()
                options.shouldMoveFile = true
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .video, fileURL: url, options: options)
            }
        } catch {
            throw PhotosSaveError.saveFailed(error.localizedDescription)
        }
    }

    private static func map(_ status: PHAuthorizationStatus) -> PhotosAddAuthorization {
        switch status {
        case .authorized, .limited: return .authorized
        case .denied: return .denied
        case .restricted: return .restricted
        case .notDetermined: return .notDetermined
        @unknown default: return .restricted
        }
    }
}

/// ADR-061 export save: adds a COPY of a finished export to the user's library (add-only, no library reads). The file
/// stays where it is, so the same result can be saved again or shared; the capture path's moving `save` is unchanged.
/// Only a change request that completes without an error is a success.
@MainActor
protocol ExportPhotosSaving: AnyObject {
    var authorization: PhotosAddAuthorization { get }
    func requestAccess() async -> PhotosAddAuthorization
    /// Throws `PhotosSaveError`; the file at `url` is never moved or deleted.
    func saveCopy(videoAt url: URL) async throws
}

extension PHPhotosLibrarySaver: ExportPhotosSaving {
    func saveCopy(videoAt url: URL) async throws {
        let status = authorization
        guard status == .authorized else { throw PhotosSaveError.notAuthorized(status) }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let options = PHAssetResourceCreationOptions()
                // The export result is kept for Save Retry and Share (ADR-061): copy, never move.
                options.shouldMoveFile = false
                options.originalFilename = url.lastPathComponent
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .video, fileURL: url, options: options)
            }
        } catch {
            throw PhotosSaveError.saveFailed((error as NSError).domain)
        }
    }
}
