// Bank data came to FinanceKit with iOS 17.4. Before that its DataType has one case, for the orders in Wallet, so that a question about the
// new case would be taken for one about orders. A program that knows the new case is told that there is no data (patcher/rewrite.cpp leaves
// the question of all others to iOS), and then does not use the rest of FinanceKit.
#include <stdbool.h>
#include <stdint.h>
__attribute__((visibility("default"))) extern const uint32_t encoreFinancialData __asm__("_$s10FinanceKit0A5StoreC8DataTypeO09financialD0yA2EmFWC");
const uint32_t encoreFinancialData = 0;
__attribute__((visibility("default"))) bool encoreFinanceAvailable(const void *type) __asm__("_$s10FinanceKit0A5StoreC15isDataAvailableySbAC0E4TypeOFZ");
bool encoreFinanceAvailable(const void *type) { return false; }
