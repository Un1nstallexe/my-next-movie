import MapKit

typealias UserLocationFinder = () async -> UserLocation
typealias LastKnownLocationReader = () -> UserLocation

enum TravelMode {
    case walking, driving
}

typealias CinemaRouteFinder = (UserLocation, Cinema, TravelMode)
    async throws -> CinemaRoute

struct CinemaRoute {
    let line: MKPolyline
    let distanceInMeters: CLLocationDistance
    let travelTime: TimeInterval
}

let noRoute = CinemaRoute(
    line: MKPolyline(coordinates: [], count: 0),
    distanceInMeters: 0,
    travelTime: 0)

struct NoRouteFound: LocalizedError {
    var errorDescription: String? {
        return "Maps found no way to this cinema."
    }
}

func findMapKitRoute(
    userLocation: UserLocation, cinema: Cinema, travelMode: TravelMode
) async throws -> CinemaRoute {
    let request = MKDirections.Request()
    request.source = MKMapItem(
        location: CLLocation(latitude: userLocation.latitude, longitude: userLocation.longitude),
        address: nil)
    request.destination = mapItemForCinema(cinema)
    request.transportType = transportTypeForMapKit(travelMode)
    let response = try await MKDirections(request: request).calculate()
    guard let route = response.routes.first else {
        throw NoRouteFound()
    }
    return CinemaRoute(
        line: route.polyline,
        distanceInMeters: route.distance,
        travelTime: route.expectedTravelTime)
}

func mapItemForCinema(_ cinema: Cinema) -> MKMapItem {
    let location = CLLocation(latitude: cinema.latitude, longitude: cinema.longitude)
    let mapItem = MKMapItem(location: location, address: nil)
    mapItem.name = cinema.name
    return mapItem
}

func transportTypeForMapKit(_ travelMode: TravelMode) -> MKDirectionsTransportType {
    switch travelMode {
    case .walking:
        return .walking
    case .driving:
        return .automobile
    }
}

func openCinemaInMaps(_ cinema: Cinema, travelMode: TravelMode) {
    let launchOptions = [MKLaunchOptionsDirectionsModeKey: launchDirectionsMode(travelMode)]
    mapItemForCinema(cinema).openInMaps(launchOptions: launchOptions)
}

private func launchDirectionsMode(_ travelMode: TravelMode) -> String {
    switch travelMode {
    case .walking:
        return MKLaunchOptionsDirectionsModeWalking
    case .driving:
        return MKLaunchOptionsDirectionsModeDriving
    }
}

func findLookAroundScene(_ cinema: Cinema) async throws -> MKLookAroundScene? {
    let request = MKLookAroundSceneRequest(mapItem: mapItemForCinema(cinema))
    return try await request.scene
}
