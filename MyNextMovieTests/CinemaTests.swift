import CoreLocation
import MapKit
import Testing

@testable import MyNextMovie

@MainActor
struct CinemaTests {
    @Test func sortsCinemasClosestFirst() {
        let sorted = cinemasSortedByDistance(testCinemas, from: testUserLocation)
        #expect(
            namesOf(sorted) == [
                "DCF", "Kino Nowe Horyzonty", "Multikino Pasaż Grunwaldzki", "Helios Magnolia",
            ])
    }

    @Test func measuresDistanceOfEveryCinema() {
        let distances = cinemasSortedByDistance(testCinemas, from: testUserLocation)
            .map(\.distanceInMeters)
        #expect(distances.allSatisfy { $0 > 0 })
        #expect(distances == distances.sorted())
    }

    @Test func sortsCinemasAtTheSameDistanceByName() {
        let first = Cinema(
            id: "b", name: "B", address: "", phoneNumber: "", website: "",
            latitude: 51.1, longitude: 17.0)
        let second = Cinema(
            id: "a", name: "A", address: "", phoneNumber: "", website: "",
            latitude: 51.1, longitude: 17.0)
        let sorted = cinemasSortedByDistance([first, second], from: testUserLocation)
        #expect(namesOf(sorted) == ["A", "B"])
    }

    @Test func findsPositionOfCinema() {
        #expect(positionOfCinema(testCinemas, cinemaId: "dcf") == 2)
        #expect(positionOfCinema(testCinemas, cinemaId: "missing") == cinemaNotFound)
        #expect(containsCinema(testCinemas, cinemaId: "dcf"))
        #expect(!containsCinema(testCinemas, cinemaId: "missing"))
    }

    @Test func unknownDistanceIsEmptyText() {
        #expect(formattedDistance(unknownDistance).isEmpty)
    }

    @Test func phoneLinkHasOnlyDigits() {
        #expect(phoneURL(testCinemaNoweHoryzonty)?.absoluteString == "tel:+48717864566")
    }

    @Test func noPhoneOrWebsiteMeansNoLink() {
        #expect(phoneURL(testCinemaHelios) == nil)
        #expect(websiteURL(testCinemaHelios) == nil)
        #expect(!hasPhoneNumber(testCinemaHelios))
        #expect(!hasWebsite(testCinemaHelios))
    }
}

@MainActor
struct WroclawCinemasTests {
    @Test func everyCinemaIsOnTheStartMap() {
        for cinema in wroclawCinemas {
            #expect(isInRegion(wroclawMapRegion, cinemaCoordinate(cinema)))
        }
    }

    @Test func idsAreUnique() {
        let ids = wroclawCinemas.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func everyCinemaHasAddressAndWebsite() {
        for cinema in wroclawCinemas {
            #expect(!cinema.address.isEmpty)
            #expect(hasWebsite(cinema))
        }
    }

    @Test func pointOutsideRegionIsNotOnTheMap() {
        let warsaw = CLLocationCoordinate2D(latitude: 52.2297, longitude: 21.0122)
        #expect(!isInRegion(wroclawMapRegion, warsaw))
    }
}

@MainActor
struct MapKitConversionTests {
    @Test func mapItemForCinemaKeepsNameAndPosition() {
        let mapItem = mapItemForCinema(testCinemaDCF)
        #expect(mapItem.name == testCinemaDCF.name)
        #expect(mapItem.location.coordinate.latitude == testCinemaDCF.latitude)
        #expect(mapItem.location.coordinate.longitude == testCinemaDCF.longitude)
    }

    @Test func travelModeBecomesMapKitTransportType() {
        #expect(transportTypeForMapKit(.walking) == .walking)
        #expect(transportTypeForMapKit(.driving) == .automobile)
    }
}
