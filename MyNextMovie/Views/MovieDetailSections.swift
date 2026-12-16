import SwiftUI

private let castListLimit = 15
private let castPhotoSize: CGFloat = 80
private let providerLogoSize: CGFloat = 56
private let providerLogoCornerRadius: CGFloat = 12
private let rowItemWidth: CGFloat = 96
private let recommendationCardWidth: CGFloat = 150

struct MovieDetailSections: View {
    let details: MovieDetails

    var body: some View {
        VStack(alignment: .leading, spacing: spacingExtraLarge) {
            TrailerButton(details: details)
            CastSection(cast: Array(details.credits.cast.prefix(castListLimit)))
            WatchProvidersSection(
                countryProviders: watchProviders(details, regionCode: watchRegionCode))
            MoreLikeThisSection(movies: details.recommendations.results)
        }
        .padding(.horizontal)
    }
}

private struct TrailerButton: View {
    let details: MovieDetails

    var body: some View {
        if let trailerAddress = trailerURL(details) {
            Link(destination: trailerAddress) {
                Label("Watch Trailer", systemImage: "play.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

private struct CastSection: View {
    let cast: [CastMember]

    var body: some View {
        if !cast.isEmpty {
            VStack(alignment: .leading, spacing: spacingMedium) {
                Text("Cast").font(.headline)
                castCards
            }
        }
    }

    private var castCards: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: spacingLarge) {
                ForEach(cast) { member in CastCard(member: member) }
            }
        }
        .scrollClipDisabled()
    }
}

private struct CastCard: View {
    let member: CastMember

    var body: some View {
        VStack(spacing: spacingExtraSmall) {
            AsyncImage(url: profileURL(member)) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                personIcon
            }
            .frame(width: castPhotoSize, height: castPhotoSize)
            .clipShape(Circle())
            Text(member.name)
                .font(.caption.weight(.semibold))
                .multilineTextAlignment(.center)
            Text(member.character)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(width: rowItemWidth)
    }

    private var personIcon: some View {
        Image(systemName: "person.fill")
            .font(.system(size: castPhotoSize * 0.4))
            .foregroundStyle(.secondary)
    }
}

private struct WatchProvidersSection: View {
    let countryProviders: CountryWatchProviders

    var body: some View {
        if hasWatchProviders(countryProviders) {
            VStack(alignment: .leading, spacing: spacingMedium) {
                Text("Where to Watch").font(.headline)
                ProviderGroup(title: "Stream", providers: countryProviders.flatrate)
                ProviderGroup(title: "Rent", providers: countryProviders.rent)
                ProviderGroup(title: "Buy", providers: countryProviders.buy)
                Text("Streaming data from JustWatch").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct ProviderGroup: View {
    let title: String
    let providers: [WatchProvider]?

    var body: some View {
        if let providers, !providers.isEmpty {
            VStack(alignment: .leading, spacing: spacingSmall) {
                Text(title).font(.subheadline.weight(.semibold))
                ProviderRow(providers: providers)
            }
        }
    }
}

private struct ProviderRow: View {
    let providers: [WatchProvider]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: spacingLarge) {
                ForEach(providers) { provider in ProviderLogo(provider: provider) }
            }
        }
        .scrollClipDisabled()
    }
}

private struct ProviderLogo: View {
    let provider: WatchProvider

    var body: some View {
        VStack(spacing: spacingExtraSmall) {
            AsyncImage(url: logoURL(provider)) { image in
                image.resizable().scaledToFit()
            } placeholder: {
                Rectangle().fill(.quaternary)
            }
            .frame(width: providerLogoSize, height: providerLogoSize)
            .clipShape(RoundedRectangle(cornerRadius: providerLogoCornerRadius, style: .continuous))
            Text(provider.providerName)
                .font(.caption2)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(width: rowItemWidth)
    }
}

private struct MoreLikeThisSection: View {
    let movies: [Movie]

    var body: some View {
        if !movies.isEmpty {
            VStack(alignment: .leading, spacing: spacingMedium) {
                Text("More Like This").font(.headline)
                movieCards
            }
        }
    }

    private var movieCards: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: spacingLarge) {
                ForEach(movies) { movie in RecommendedMovie(movie: movie) }
            }
        }
        .scrollClipDisabled()
    }
}

private struct RecommendedMovie: View {
    let movie: Movie

    var body: some View {
        NavigationLink(value: movie) {
            MovieCardView(movie: movie)
        }
        .buttonStyle(.plain)
        .frame(width: recommendationCardWidth)
    }
}
