import PencilKit
import SwiftUI

/// A canvas for sketching a companion with a finger or Apple Pencil. The sketch becomes the starting point
/// for designing and drawing it.
struct SketchPadView: View {
    let onDone: (PKDrawing) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var drawing = PKDrawing()

    var body: some View {
        NavigationStack {
            SketchCanvas(drawing: $drawing)
                .background(Color.white)
                .overlay(alignment: .top) {
                    if drawing.strokes.isEmpty {
                        Text("Draw your companion: a rough sketch is plenty.")
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(.secondary)
                            .padding(.top, 24)
                            .allowsHitTesting(false)
                    }
                }
                .navigationTitle("Sketch")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Use Sketch") {
                            onDone(drawing)
                            dismiss()
                        }
                        .fontWeight(.semibold)
                        .disabled(drawing.strokes.isEmpty)
                    }
                    ToolbarItem(placement: .bottomBar) {
                        Button("Clear", systemImage: "trash") { drawing = PKDrawing() }
                            .disabled(drawing.strokes.isEmpty)
                    }
                }
        }
        // The canvas is always white paper, so keep the ink and tools in their light appearance.
        .environment(\.colorScheme, .light)
    }
}

private struct SketchCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.drawingPolicy = .anyInput
        canvas.backgroundColor = .white
        canvas.overrideUserInterfaceStyle = .light
        canvas.tool = PKInkingTool(.pen, color: .black, width: 6)
        canvas.delegate = context.coordinator
        context.coordinator.toolPicker.setVisible(true, forFirstResponder: canvas)
        context.coordinator.toolPicker.addObserver(canvas)
        canvas.becomeFirstResponder()
        return canvas
    }

    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        if canvas.drawing != drawing {
            canvas.drawing = drawing
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(drawing: $drawing)
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        let toolPicker = PKToolPicker()
        private let drawing: Binding<PKDrawing>

        init(drawing: Binding<PKDrawing>) {
            self.drawing = drawing
        }

        func canvasViewDrawingDidChange(_ canvas: PKCanvasView) {
            drawing.wrappedValue = canvas.drawing
        }
    }
}
