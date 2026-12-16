import MapKit
import SwiftUI

private let detailMapHeight: CGFloat = 240
private let lookAroundHeight: CGFloat = 220

struct CinemaDetailView: View {
    let cinema: Cinema
    @State private var viewModel: CinemaDetailViewModel
    @State private var lookAroundScene: MKLookAroundScene?

    init(cinema: Cinema, userLocation: UserLocation, findRoute: @escaping CinemaRouteFinder) {
        self.cinema = cinema
        _viewModel = State(
            initialValue: CinemaDetailViewModel(
                cinema: cinema, userLocation: userLocation, findRoute: findRoute))
    }

    var body: some View {
        List {
            mapSection
            addressSection
            wayThereSection
            linksSection
            lookAroundSection
        }
        .navigationTitle(cinema.name)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: viewModel.travelMode) { await viewModel.loadRoute() }
        .task { lookAroundScene = try? await findLookAroundScene(cinema) }
    }

    private var mapSection: some View {
        Section {
            Map {
                cinemaPin
                MapPolyline(viewModel.route.line)
            }
            .frame(height: detailMapHeight)
            .listRowInsets(EdgeInsets())
        }
    }

    private var cinemaPin: some MapContent {
        Marker(
            cinema.name, systemImage: symbolNameCinema, coordinate: cinemaCoordinate(cinema))
    }

    private var addressSection: some View {
        Section {
            Text(cinema.address)
            if cinema.distanceInMeters != unknownDistance {
                Text(formattedDistance(cinema.distanceInMeters)).foregroundStyle(.secondary)
            }
        }
    }

    private var wayThereSection: some View {
        Section("Way There") {
            Picker("Way There", selection: $viewModel.travelMode) {
                Label("Walk", systemImage: symbolNameWalking).tag(TravelMode.walking)
                Label("Drive", systemImage: symbolNameDriving).tag(TravelMode.driving)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            routeStatus
        }
    }

    @ViewBuilder
    private var routeStatus: some View {
        switch viewModel.routeState {
        case .idle:
            EmptyView()
        case .loading:
            ProgressView().frame(maxWidth: .infinity)
        case .loaded:
            Text(viewModel.routeSummary(viewModel.route))
        case .failed:
            Text(viewModel.errorMessage)
                .foregroundStyle(.secondary)
        }
    }

    private var linksSection: some View {
        Section {
            Button {
                openCinemaInMaps(cinema, travelMode: viewModel.travelMode)
            } label: {
                Label("Directions in Maps", systemImage: symbolNameDirections)
            }
            if let phone = phoneURL(cinema) {
                Link(destination: phone) { Label(cinema.phoneNumber, systemImage: symbolNamePhone) }
            }
            if let website = websiteURL(cinema) {
                Link(destination: website) { Label("Website", systemImage: symbolNameWebsite) }
            }
        }
    }

    @ViewBuilder
    private var lookAroundSection: some View {
        if let lookAroundScene {
            Section("Look Around") {
                lookAroundPreview(lookAroundScene)
            }
        }
    }

    private func lookAroundPreview(_ scene: MKLookAroundScene) -> some View {
        LookAroundPreview(initialScene: scene)
            .frame(height: lookAroundHeight)
            .listRowInsets(EdgeInsets())
    }
}
