// iOS 16+ UIKit Swift 扩展兼容层（openNotificationSettingsURLString / UIBarButtonItemGroup.fixedGroup）
// 编译参数：-module-name EncoreUIKit15 -Xfrontend -module-abi-name UIKit
import UIKit

extension UIApplication {
    public class var openNotificationSettingsURLString: String {
        UIApplication.openSettingsURLString
    }
}

extension UIBarButtonItemGroup {
    public static func fixedGroup(representativeItem: UIBarButtonItem? = nil, items: [UIBarButtonItem]) -> UIBarButtonItemGroup {
        UIBarButtonItemGroup(barButtonItems: items, representativeItem: representativeItem)
    }
}
