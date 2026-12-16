import CoreLocation

private let locationTimeout = Duration.seconds(10)

func findUserLocation() async -> UserLocation {
    return await withTaskGroup(of: UserLocation.self) { group in
        group.addTask { await freshUserLocation() }
        group.addTask {
            try? await Task.sleep(for: locationTimeout)
            return fallbackUserLocation
        }
        let first = await group.next() ?? fallbackUserLocation
        group.cancelAll()
        return first
    }
}

func lastKnownUserLocation() -> UserLocation {
    guard let location = CLLocationManager().location else {
        return fallbackUserLocation
    }
    return userLocation(from: location)
}

private func freshUserLocation() async -> UserLocation {
    let session = CLServiceSession(authorization: .whenInUse)
    defer { session.invalidate() }
    do {
        for try await update in CLLocationUpdate.liveUpdates() {
            if update.authorizationDenied {
                return fallbackUserLocation
            }
            if let location = update.location {
                return userLocation(from: location)
            }
        }
    } catch {
        return fallbackUserLocation
    }
    return fallbackUserLocation
}

private func userLocation(from location: CLLocation) -> UserLocation {
    return UserLocation(
        latitude: location.coordinate.latitude,
        longitude: location.coordinate.longitude,
        isKnown: true)
}
