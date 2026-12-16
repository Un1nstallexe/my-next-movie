import Observation

@Observable
final class CinemaMapViewModel {
    var visibleRegion = wroclawMapRegion
    var selectedCinemaId = noCinemaSelected
    private(set) var cinemas: [Cinema]
    private(set) var userLocation = fallbackUserLocation
    private(set) var isLocating = false
    private(set) var isLocationUnavailable = false

    private let findFreshLocation: UserLocationFinder
    private let lastKnownLocation: LastKnownLocationReader
    private var hasLocated = false

    init(
        cinemas: [Cinema],
        findUserLocation: @escaping UserLocationFinder,
        lastKnownLocation: @escaping LastKnownLocationReader = { fallbackUserLocation }
    ) {
        self.cinemas = cinemasSortedByDistance(cinemas, from: fallbackUserLocation)
        self.findFreshLocation = findUserLocation
        self.lastKnownLocation = lastKnownLocation
    }

    func locateUserIfNeeded() async {
        if hasLocated {
            return
        }
        hasLocated = true
        await locateUser()
    }

    func locateUser() async {
        let lastKnown = lastKnownLocation()
        if lastKnown.isKnown {
            adoptLocation(lastKnown)
        }
        isLocating = true
        let freshLocation = await findFreshLocation()
        if freshLocation.isKnown {
            adoptLocation(freshLocation)
        }
        isLocating = false
        isLocationUnavailable = !userLocation.isKnown
    }

    func toggleCinema(_ cinema: Cinema) {
        if selectedCinemaId == cinema.id {
            selectedCinemaId = noCinemaSelected
        } else {
            selectedCinemaId = cinema.id
        }
    }

    private func adoptLocation(_ location: UserLocation) {
        userLocation = location
        cinemas = cinemasSortedByDistance(cinemas, from: location)
    }
}
