import CoreLocation
import Foundation

// Lab 6: the data types of the Cinemas tab are ready.

/// Distance of a cinema before the app knows where the user is.
nonisolated let unknownDistance: CLLocationDistance = -1

/// A cinema in Wrocław, a plain struct,
/// so the views and tests do not depend on `MKMapItem`.
nonisolated struct Cinema: Identifiable, Hashable {
    let id: String
    let name: String
    let address: String  // empty when unknown
    let phoneNumber: String  // empty when unknown
    let website: String  // empty when unknown
    let latitude: CLLocationDegrees
    let longitude: CLLocationDegrees
    var distanceInMeters = unknownDistance
}

/// Where the user is. `isKnown` is false when the app does not know it.
nonisolated struct UserLocation: Equatable {
    let latitude: CLLocationDegrees
    let longitude: CLLocationDegrees
    let isKnown: Bool
}

let noCinemaSelected = ""
let cinemaNotFound = -1
nonisolated let fallbackCoordinate = CLLocationCoordinate2D(
    latitude: 51.1100, longitude: 17.0320)
nonisolated let fallbackUserLocation = UserLocation(
    latitude: fallbackCoordinate.latitude,
    longitude: fallbackCoordinate.longitude,
    isKnown: false)

func cinemaCoordinate(_ cinema: Cinema) -> CLLocationCoordinate2D {
    return CLLocationCoordinate2D(latitude: cinema.latitude, longitude: cinema.longitude)
}

func userCoordinate(_ userLocation: UserLocation) -> CLLocationCoordinate2D {
    return CLLocationCoordinate2D(
        latitude: userLocation.latitude, longitude: userLocation.longitude)
}

func distanceInMeters(
    from start: CLLocationCoordinate2D, to end: CLLocationCoordinate2D
) -> CLLocationDistance {
    let startLocation = CLLocation(latitude: start.latitude, longitude: start.longitude)
    let endLocation = CLLocation(latitude: end.latitude, longitude: end.longitude)
    return startLocation.distance(from: endLocation)
}

func cinemasSortedByDistance(_ cinemas: [Cinema], from userLocation: UserLocation) -> [Cinema] {
    let cinemasWithDistance = cinemas.map { cinema in
        var cinemaWithDistance = cinema
        cinemaWithDistance.distanceInMeters =
            userLocation.isKnown
            ? distanceInMeters(from: userCoordinate(userLocation), to: cinemaCoordinate(cinema))
            : unknownDistance
        return cinemaWithDistance
    }
    return cinemasWithDistance.sorted(by: isCloser)
}

func isCloser(_ first: Cinema, _ second: Cinema) -> Bool {
    if first.distanceInMeters != second.distanceInMeters {
        return first.distanceInMeters < second.distanceInMeters
    }
    return first.name < second.name
}

func positionOfCinema(_ cinemas: [Cinema], cinemaId: String) -> Int {
    return cinemas.firstIndex(where: { $0.id == cinemaId }) ?? cinemaNotFound
}

func containsCinema(_ cinemas: [Cinema], cinemaId: String) -> Bool {
    return positionOfCinema(cinemas, cinemaId: cinemaId) != cinemaNotFound
}

func formattedDistance(_ distance: CLLocationDistance) -> String {
    if distance == unknownDistance {
        return ""
    }
    if distance < 1000 {
        return "\(Int(distance.rounded())) m"
    }
    return String(format: "%.1f km", distance / 1000)
}

func phoneURL(_ cinema: Cinema) -> URL? {
    let digits = cinema.phoneNumber.filter { character in character.isNumber || character == "+" }
    if digits.isEmpty {
        return nil
    }
    return URL(string: "tel:" + digits)
}

func hasPhoneNumber(_ cinema: Cinema) -> Bool {
    return phoneURL(cinema) != nil
}

func websiteURL(_ cinema: Cinema) -> URL? {
    if cinema.website.isEmpty {
        return nil
    }
    return URL(string: cinema.website)
}

func hasWebsite(_ cinema: Cinema) -> Bool {
    return websiteURL(cinema) != nil
}
