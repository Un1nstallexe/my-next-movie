import MapKit
import SwiftUI

enum CinemaMapPlacement {
    case tab, sheet
}

struct CinemaMapView: View {
    @Bindable var viewModel: CinemaMapViewModel
    let findRoute: CinemaRouteFinder
    let placement: CinemaMapPlacement

    @Environment(\.dismiss) private var dismiss
    @State private var cameraPosition = MapCameraPosition.region(wroclawMapRegion)
    @State private var path: [Cinema] = []

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                map
                locationNotice
                cinemaList
            }
            .navigationTitle("Cinemas")
            .navigationDestination(for: Cinema.self) { cinema in
                cinemaDetail(cinema)
            }
            .toolbar { doneButton }
            .task { await viewModel.locateUserIfNeeded() }
        }
    }

    private var map: some View {
        Map(position: $cameraPosition, selection: mapSelection) {
            UserAnnotation()
            ForEach(viewModel.cinemas) { cinema in
                cinemaMarker(cinema)
            }
        }
        .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
        .mapControls {
            MapUserLocationButton()
            MapCompass()
        }
        .onMapCameraChange { context in
            viewModel.visibleRegion = context.region
        }
        .containerRelativeFrame(.vertical) { length, _ in length * 0.45 }
    }

    private func cinemaDetail(_ cinema: Cinema) -> some View {
        CinemaDetailView(
            cinema: cinema,
            userLocation: viewModel.userLocation,
            findRoute: findRoute)
    }

    private func cinemaMarker(_ cinema: Cinema) -> some MapContent {
        Marker(cinema.name, systemImage: symbolNameCinema, coordinate: cinemaCoordinate(cinema))
            .tag(cinema.id)
    }

    private var mapSelection: Binding<String?> {
        Binding(
            get: { viewModel.selectedCinemaId.isEmpty ? nil : viewModel.selectedCinemaId },
            set: { viewModel.selectedCinemaId = $0 ?? noCinemaSelected })
    }

    @ViewBuilder
    private var locationNotice: some View {
        if viewModel.isLocationUnavailable {
            Label(
                "Turn on location to see distances and routes.",
                systemImage: symbolNameLocationOff
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(spacingSmall)
        }
    }

    private var cinemaList: some View {
        ScrollViewReader { proxy in
            List(viewModel.cinemas) { cinema in
                cinemaRow(cinema).id(cinema.id)
            }
            .onChange(of: viewModel.selectedCinemaId) { _, cinemaId in
                withAnimation { proxy.scrollTo(cinemaId) }
            }
        }
    }

    private func cinemaRow(_ cinema: Cinema) -> some View {
        HStack {
            Button {
                select(cinema)
            } label: {
                cinemaInfo(cinema)
            }
            .buttonStyle(.plain)
            Text(formattedDistance(cinema.distanceInMeters))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            detailsButton(cinema)
        }
        .listRowBackground(
            cinema.id == viewModel.selectedCinemaId
                ? Color.accentColor.opacity(0.15) : Color.clear)
    }

    private func cinemaInfo(_ cinema: Cinema) -> some View {
        VStack(alignment: .leading, spacing: spacingTiny) {
            Text(cinema.name)
                .font(.headline)
            Text(cinema.address)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func detailsButton(_ cinema: Cinema) -> some View {
        Button {
            path.append(cinema)
        } label: {
            Image(systemName: symbolNameDetails)
        }
        .buttonStyle(.borderless)
    }

    private func select(_ cinema: Cinema) {
        viewModel.toggleCinema(cinema)
        if viewModel.selectedCinemaId == cinema.id {
            cameraPosition = .region(
                regionMoved(viewModel.visibleRegion, to: cinemaCoordinate(cinema)))
        }
    }

    @ToolbarContentBuilder
    private var doneButton: some ToolbarContent {
        if placement == .sheet {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
    }
}
