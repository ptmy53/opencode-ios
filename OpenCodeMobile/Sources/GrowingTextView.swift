import SwiftUI
import UIKit

/// Mesaj yazma alanı: içerikle birlikte en fazla `maxHeight` yüksekliğine kadar
/// büyür, sonra kendi içinde kaydırılır. `TextField(axis: .vertical)` klavye
/// açılınca kalan tüm yüksekliği kapladığı için bu görünüm kullanılır.
struct GrowingTextView: UIViewRepresentable {
    @Binding var text: String
    var maxHeight: CGFloat = 140
    var minHeight: CGFloat = 36

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = UIEdgeInsets(top: 8, left: 0, bottom: 8, right: 0)
        view.textContainer.lineFragmentPadding = 0
        view.font = .preferredFont(forTextStyle: .body)
        view.adjustsFontForContentSizeCategory = true
        view.textColor = UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(rgb: 0xF5F5F7) : UIColor(rgb: 0x111114)
        }
        view.tintColor = UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(rgb: 0xFAB283) : UIColor(rgb: 0x1C4DC2)
        }
        view.delegate = context.coordinator
        view.setContentCompressionResistancePriority(.required, for: .vertical)
        view.setContentHuggingPriority(.required, for: .vertical)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        if view.text != text {
            view.text = text
            if view.isFirstResponder {
                let length = (text as NSString).length
                view.selectedRange = NSRange(location: length, length: 0)
            }
        }
        view.font = .preferredFont(forTextStyle: .body)
        let width = view.bounds.width > 0 ? view.bounds.width : (UIScreen.main.bounds.width - 40)
        let fitting = view.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        view.isScrollEnabled = fitting > maxHeight
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        let width = proposal.width ?? (UIScreen.main.bounds.width - 40)
        let fitting = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        let height = min(max(fitting, minHeight), maxHeight)
        return CGSize(width: width, height: ceil(height))
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: GrowingTextView

        init(_ parent: GrowingTextView) {
            self.parent = parent
        }

        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
            textView.invalidateIntrinsicContentSize()
        }
    }
}
