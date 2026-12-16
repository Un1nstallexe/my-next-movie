import MapKit
import Testing

@testable import MyNextMovie

@MainActor
struct CinemaMapViewModelTests {
    @Test func showsCinemasAtOnceByName() {
        let viewModel = CinemaMapViewModel(
            cinemas: testCinemas, findUserLocation: { testUserLocation })
        #expect(
            namesOf(viewModel.cinemas) == [
                "DCF", "Helios Magnolia", "Kino Nowe Horyzonty", "Multikino Pasaż Grunwaldzki",
            ])
    }

    @Test func sortsByDistanceOnceUserIsFound() async {
        let viewModel = CinemaMapViewModel(
            cinemas: testCinemas, findUserLocation: { testUserLocation })
        await viewModel.locateUser()
        #expect(viewModel.cinemas.first?.name == "DCF")
    }

    @Test func lastKnownLocationIsUsedWhenNoFreshOneComes() async {
        let viewModel = CinemaMapViewModel(
            cinemas: testCinemas,
            findUserLocation: { fallbackUserLocation },
            lastKnownLocation: { testUserLocation })
        await viewModel.locateUser()
        #expect(viewModel.userLocation == testUserLocation)
        #expect(viewModel.cinemas.first?.name == "DCF")
    }

    @Test func freshLocationReplacesLastKnownOne() async {
        let lastKnown = UserLocation(latitude: 51.1100, longitude: 17.0320, isKnown: true)
        let viewModel = CinemaMapViewModel(
            cinemas: testCinemas,
            findUserLocation: { testUserLocation },
            lastKnownLocation: { lastKnown })
        await viewModel.locateUser()
        #expect(viewModel.userLocation == testUserLocation)
    }

    @Test func saysWhenLocationIsUnavailable() async {
        let unavailable = CinemaMapViewModel(
            cinemas: testCinemas, findUserLocation: { fallbackUserLocation })
        await unavailable.locateUser()
        #expect(unavailable.isLocationUnavailable)

        let available = CinemaMapViewModel(
            cinemas: testCinemas, findUserLocation: { testUserLocation })
        await available.locateUser()
        #expect(!available.isLocationUnavailable)
    }

    @Test func asksForLocationOnlyOnce() async {
        var questions = 0
        let viewModel = CinemaMapViewModel(
            cinemas: testCinemas,
            findUserLocation: {
                questions += 1
                return testUserLocation
            })
        await viewModel.locateUserIfNeeded()
        await viewModel.locateUserIfNeeded()
        #expect(questions == 1)
    }

    @Test func togglesSelection() {
        let viewModel = CinemaMapViewModel(
            cinemas: testCinemas, findUserLocation: { testUserLocation })
        viewModel.toggleCinema(testCinemaDCF)
        #expect(viewModel.selectedCinemaId == testCinemaDCF.id)
        viewModel.toggleCinema(testCinemaDCF)
        #expect(viewModel.selectedCinemaId == noCinemaSelected)
    }
}

@MainActor
struct CinemaDetailViewModelTests {
    @Test func findsNoRouteWithoutLocation() async {
        var searches = 0
        let viewModel = makeCinemaDetail(
            userLocation: fallbackUserLocation,
            findRoute: { _, _, _ in
                searches += 1
                return noRoute
            })
        await viewModel.loadRoute()
        #expect(searches == 0)
        #expect(viewModel.routeState == .idle)
    }

    @Test func findsRouteForSelectedTravelMode() async {
        let viewModel = makeCinemaDetail(findRoute: { _, _, travelMode in
            return testRoute(distance: travelMode == .walking ? 950 : 4_000)
        })
        viewModel.travelMode = .driving
        await viewModel.loadRoute()
        #expect(viewModel.route.distanceInMeters == 4_000)
        #expect(viewModel.routeState == .loaded)
    }

    @Test func showsErrorWhenRouteFails() async {
        let viewModel = makeCinemaDetail(findRoute: { _, _, _ in throw NoRouteFound() })
        await viewModel.loadRoute()
        #expect(viewModel.routeState == .failed)
        #expect(viewModel.errorMessage == "Maps found no way to this cinema.")
    }

    @Test func routeSummaryHasTimeAndDistance() {
        let viewModel = makeCinemaDetail()
        let summary = viewModel.routeSummary(testRoute(distance: 950, travelTime: 720))
        #expect(summary == "12 min · 950 m")
    }
}

@MainActor
private func makeCinemaDetail(
    userLocation: UserLocation = testUserLocation,
    findRoute: @escaping CinemaRouteFinder = { _, _, _ in noRoute }
) -> CinemaDetailViewModel {
    return CinemaDetailViewModel(
        cinema: testCinemaDCF, userLocation: userLocation, findRoute: findRoute)
}

@MainActor
private func testRoute(
    distance: CLLocationDistance, travelTime: TimeInterval = 720
) -> CinemaRoute {
    return CinemaRoute(
        line: MKPolyline(coordinates: [], count: 0),
        distanceInMeters: distance,
        travelTime: travelTime)
}
