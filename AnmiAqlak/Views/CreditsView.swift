import SwiftUI

/// Who made what. The café and night sounds are mixed from public-domain (CC0) recordings;
/// CC0 needs no credit, but the recordists deserve one. Generated from Scripts/audio_sources.json.
struct CreditsView: View {
    struct Credit: Identifiable {
        let title: String
        let author: String
        let url: String
        let forCafe: Bool
        var id: String { url }
    }

    static let recordings: [Credit] = [
        Credit(title: "Ambience Coffee Shop 2", author: "JarredGibb", url: "https://freesound.org/people/JarredGibb/sounds/233281/", forCafe: true),
        Credit(title: "Small coffee shop quiet", author: "JarredGibb", url: "https://freesound.org/people/JarredGibb/sounds/244915/", forCafe: true),
        Credit(title: "Coffee Grinder", author: "Gutek", url: "https://freesound.org/people/Gutek/sounds/201600/", forCafe: true),
        Credit(title: "Making a Cappuccino", author: "TheWAVLab", url: "https://freesound.org/people/TheWAVLab/sounds/624512/", forCafe: true),
        Credit(title: "Espresso Machine (Automatic)", author: "BageBoy", url: "https://freesound.org/people/BageBoy/sounds/402845/", forCafe: true),
        Credit(title: "240103-Milk frothing and cleaning steam wand 1", author: "markdmurray", url: "https://freesound.org/people/markdmurray/sounds/718196/", forCafe: true),
        Credit(title: "Spoon and Cup", author: "Holly6674", url: "https://freesound.org/people/Holly6674/sounds/366205/", forCafe: true),
        Credit(title: "Spoon in coffee cup", author: "ScottStanderfer1", url: "https://freesound.org/people/ScottStanderfer1/sounds/533789/", forCafe: true),
        Credit(title: "Clinking of glass", author: "egnu", url: "https://freesound.org/people/egnu/sounds/748571/", forCafe: true),
        Credit(title: "stir tea in cup", author: "cupido-1", url: "https://freesound.org/people/cupido-1/sounds/433539/", forCafe: true),
        Credit(title: "Night Crickets Back Porch", author: "hdfreema", url: "https://freesound.org/people/hdfreema/sounds/333221/", forCafe: false),
        Credit(title: "Crickets At Night - Raw sound", author: "Defelozedd94", url: "https://freesound.org/people/Defelozedd94/sounds/522299/", forCafe: false),
        Credit(title: "Toads and frogs at night (Diafarabe, Mali)", author: "felix.blume", url: "https://freesound.org/people/felix.blume/sounds/135561/", forCafe: false),
        Credit(title: "owl_hooting_000102_0145S3 002-070 000-002 068-074", author: "Gerent", url: "https://freesound.org/people/Gerent/sounds/558396/", forCafe: false),
        Credit(title: "owl", author: "Anthousai", url: "https://freesound.org/people/Anthousai/sounds/398734/", forCafe: false)
    ]

    var body: some View {
        List {
            Section {
                ForEach(Self.recordings.filter(\.forCafe)) { row($0) }
            } header: {
                Text(loc("Coffee shop sound"))
            } footer: {
                Text(loc("Public-domain (CC0) recordings from Freesound, mixed for this app."))
            }
            Section {
                ForEach(Self.recordings.filter { !$0.forCafe }) { row($0) }
            } header: {
                Text(loc("Night crickets sound"))
            } footer: {
                Text(loc("Public-domain (CC0) recordings from Freesound, mixed for this app."))
            }
            Section(loc("Everything else")) {
                Label(loc("The other sounds are synthesised for this app."), systemImage: "waveform")
                Label(loc("Planets, plants and the icon are original art made for this app."), systemImage: "paintpalette.fill")
                Link(destination: URL(string: "https://github.com/batoulapps/adhan-swift")!) {
                    Label(loc("Prayer times: Adhan by Batoul Apps (MIT licence)"), systemImage: "moon.stars.fill")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .appBackground()
        .navigationTitle(loc("Credits"))
        .accessibilityIdentifier("credits")
    }

    private func row(_ c: Credit) -> some View {
        Link(destination: URL(string: c.url)!) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: c.title).foregroundStyle(Theme.text).lineLimit(2)
                Text(verbatim: c.author + " · CC0").font(.caption).foregroundStyle(Theme.textMuted)
            }
        }
        .listRowBackground(Theme.surface)
    }
}
