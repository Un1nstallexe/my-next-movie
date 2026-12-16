import Foundation
import Observation

private let secondsInMinute: TimeInterval = 60

@Observable
final class CinemaDetailViewModel {
    var travelMode = TravelMode.walking
    private(set) var routeState = LoadState.idle
    private(set) var route = noRoute
    private(set) var errorMessage = ""

    let cinema: Cinema
    let userLocation: UserLocation
    private let findRoute: CinemaRouteFinder

    init(cinema: Cinema, userLocation: UserLocation, findRoute: @escaping CinemaRouteFinder) {
        self.cinema = cinema
        self.userLocation = userLocation
        self.findRoute = findRoute
    }

    var canFindRoute: Bool {
        return userLocation.isKnown
    }

    func loadRoute() async {
        guard canFindRoute else {
            return
        }
        routeState = .loading
        errorMessage = ""
        do {
            let foundRoute = try await findRoute(userLocation, cinema, travelMode)
            if Task.isCancelled {
                return
            }
            route = foundRoute
            routeState = .loaded
        } catch {
            if Task.isCancelled {
                return
            }
            errorMessage = error.localizedDescription
            routeState = .failed
        }
    }

    func formattedTravelTime(_ travelTime: TimeInterval) -> String {
        let minutes = Int((travelTime / secondsInMinute).rounded())
        return "\(minutes) min"
    }

    func routeSummary(_ route: CinemaRoute) -> String {
        return formattedTravelTime(route.travelTime)
            + textSeparator
            + formattedDistance(route.distanceInMeters)
    }
}
