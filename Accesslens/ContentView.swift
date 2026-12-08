import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Image(systemName: "eye.circle.fill")
                        .font(.system(size: 60))
                        .foregroundStyle(.blue)
                        .accessibilityHidden(true)

                    Text("AccessLens")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)

                    Text("Your world, made accessible.")
                        .font(.title3)
                        .foregroundStyle(.secondary)

                    Text("Explore")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)

                    NavigationLink {
                        Text("Object detection coming soon")
                            .navigationTitle("Detect Objects")
                    } label: {
                        AccessLensCard(title: "Detect Objects",
                                       subtitle: "Understand your surroundings",
                                       icon: "viewfinder", color: .blue)
                    }

                    NavigationLink {
                        ReadTextView()
                    } label: {
                        AccessLensCard(title: "Read Text",
                                       subtitle: "Scan and listen to printed text",
                                       icon: "text.viewfinder", color: .purple)
                    }

                    NavigationLink {
                        Text("AI assistant coming soon")
                            .navigationTitle("Ask AI")
                    } label: {
                        AccessLensCard(title: "Ask AI",
                                       subtitle: "Understand your documents",
                                       icon: "sparkles", color: .teal)
                    }

                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "shield.lefthalf.filled")
                            .font(.title2)
                            .foregroundStyle(.green)
                            .accessibilityHiddenServices(true)

                        VStack(alignment: .leading, spacing: 5) {
                            Text("Privacy by Design")
                                .font(.headline)
                            Text("Designed for on-device intelligence.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.thinMaterial,
                                in: RoundedRectangle(cornerRadius: 20))
                }
                .padding(24)
            }
            .buttonStyle(.plain)
        }
    }
}

struct AccessLensCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title)
                .foregroundStyle(color)
                .frame(width: 56, height: 56)
                .background(color.opacity(0.15),
                            in: RoundedRectangle(cornerRadius: 16))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial,
                    in: RoundedRectangle(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ContentView()
}

