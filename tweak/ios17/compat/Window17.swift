// WindowGroup(id:title:lazyContent:), which every initializer of WindowGroup is inlined to by a newer SDK. iOS 17.0 makes the content at once.
import SwiftUI

extension WindowGroup {
    @_silgen_name("$s7SwiftUI11WindowGroupV2id5title11lazyContentACyxGSSSg_AA4TextVSgxyctcfC")
    public nonisolated init(encoreID id: String?, title: Text?, lazyContent: @escaping () -> Content) {
        switch (id, title) {
        case let (id?, title?): self.init(title, id: id, content: lazyContent)
        case let (id?, nil): self.init(id: id, content: lazyContent)
        case let (nil, title?): self.init(title, content: lazyContent)
        case (nil, nil): self.init(content: lazyContent)
        }
    }
}
