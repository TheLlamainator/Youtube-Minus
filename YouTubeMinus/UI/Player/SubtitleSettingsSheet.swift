import SwiftUI

struct SubtitleSettingsSheet: View {
    @ObservedObject var settings: SubtitleSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                // Enable/Disable
                Section {
                    Toggle("Show Subtitles", isOn: $settings.isEnabled)
                        .tint(.ymAccent)
                        .foregroundColor(.ymTextPrimary)
                } header: {
                    Text("DISPLAY")
                        .foregroundColor(.ymTextSecondary)
                }
                .listRowBackground(Color.ymSurface)

                // Size
                Section {
                    Picker("Text Size", selection: $settings.size) {
                        ForEach(SubtitleSize.allCases) { size in
                            Text(size.rawValue).tag(size)
                        }
                    }
                    .foregroundColor(.ymTextPrimary)
                    .pickerStyle(.menu)
                    .accentColor(.ymAccent)
                } header: {
                    Text("SIZE")
                        .foregroundColor(.ymTextSecondary)
                }
                .listRowBackground(Color.ymSurface)

                // Outline
                Section {
                    Picker("Outline", selection: $settings.outlineStyle) {
                        ForEach(SubtitleOutlineStyle.allCases) { style in
                            Text(style.rawValue).tag(style)
                        }
                    }
                    .foregroundColor(.ymTextPrimary)
                    .pickerStyle(.menu)
                    .accentColor(.ymAccent)
                } header: {
                    Text("OUTLINE")
                        .foregroundColor(.ymTextSecondary)
                }
                .listRowBackground(Color.ymSurface)

                // Animation
                Section {
                    Picker("Animation", selection: $settings.animation) {
                        ForEach(SubtitleAnimation.allCases) { style in
                            Text(style.rawValue).tag(style)
                        }
                    }
                    .foregroundColor(.ymTextPrimary)
                    .pickerStyle(.menu)
                    .accentColor(.ymAccent)
                } header: {
                    Text("ANIMATION")
                        .foregroundColor(.ymTextSecondary)
                }
                .listRowBackground(Color.ymSurface)

                // Background opacity
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Background Opacity")
                                .foregroundColor(.ymTextPrimary)
                            Spacer()
                            Text("\(Int(settings.backgroundColor * 100))%")
                                .foregroundColor(.ymTextSecondary)
                                .monospacedDigit()
                        }
                        Slider(value: $settings.backgroundColor, in: 0...1, step: 0.05)
                            .tint(.ymAccent)
                    }
                } header: {
                    Text("BACKGROUND")
                        .foregroundColor(.ymTextSecondary)
                }
                .listRowBackground(Color.ymSurface)

                // Preview
                Section {
                    VStack(spacing: 12) {
                        previewSubtitle
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                } header: {
                    Text("PREVIEW")
                        .foregroundColor(.ymTextSecondary)
                }
                .listRowBackground(Color.ymSurface)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.ymBackground)
            .navigationTitle("Subtitle Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundColor(.ymAccent)
                }
            }
        }
    }

    private var previewSubtitle: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.black)
                .frame(height: 80)

            if settings.outlineStyle != .none {
                Text("This is a subtitle preview")
                    .font(.system(size: settings.size.fontSize, weight: .medium))
                    .foregroundColor(.white)
                    .shadow(color: .black, radius: settings.outlineStyle.strokeWidth, x: 0, y: 0)
                    .shadow(color: .black, radius: settings.outlineStyle.strokeWidth, x: 1, y: 1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(settings.backgroundColor))
                    .cornerRadius(6)
            } else {
                Text("This is a subtitle preview")
                    .font(.system(size: settings.size.fontSize, weight: .medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(settings.backgroundColor))
                    .cornerRadius(6)
            }
        }
    }
}

#Preview {
    SubtitleSettingsSheet(settings: SubtitleSettings.shared)
        .preferredColorScheme(.dark)
}
