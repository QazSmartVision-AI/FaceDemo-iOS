import SwiftUI

/// The enrolled people, with delete and delete all.
struct EnrolledView: View {
    @EnvironmentObject private var model: AppModel
    @State private var people: [Person] = []
    @State private var pendingDelete: Person?
    @State private var confirmDeleteAll = false

    var body: some View {
        Group {
            if people.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "person.3").font(.largeTitle).foregroundStyle(.secondary)
                    Text("No faces enrolled").font(.headline)
                    Text("Use Enroll face on the home screen to add people.").foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(people) { person in
                        HStack(spacing: 12) {
                            FaceThumbnail(image: DemoEngine.shared.store.thumbnail(person.id), size: 52)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(person.name).font(.headline)
                                Text("\(person.photoCount == 1 ? "1 photo" : "\(person.photoCount) photos") · \(person.enrolledAt.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .swipeActions {
                            Button("Delete", role: .destructive) { pendingDelete = person }
                        }
                    }
                }
            }
        }
        .navigationTitle("Enrolled faces")
        .toolbar {
            if !people.isEmpty {
                Button("Delete all", role: .destructive) { confirmDeleteAll = true }
            }
        }
        .onAppear(perform: reload)
        .confirmationDialog(pendingDelete.map { "Delete \($0.name)?" } ?? "",
                            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let person = pendingDelete { delete { try DemoEngine.shared.store.delete(person.id) } }
            }
        } message: {
            Text("Their face data will be removed from this device.")
        }
        .confirmationDialog("Delete all enrolled faces?", isPresented: $confirmDeleteAll, titleVisibility: .visible) {
            Button("Delete all", role: .destructive) { delete { try DemoEngine.shared.store.deleteAll() } }
        } message: {
            Text("Everyone's face data will be removed from this device.")
        }
    }

    private func reload() {
        people = DemoEngine.shared.store.people
        model.enrolledCount = people.count
    }

    private func delete(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            model.show("Something went wrong: \(error.localizedDescription)")
        }
        reload()
    }
}
