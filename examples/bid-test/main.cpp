// Standalone Intel BID smoke test (e.g. for volume calculations outside the
// TWS API). Uses the same extern "C" __bid64_* ABI as Decimal.cpp in the
// TWS API client; the installed headers (include/bid/bid_functions.h) declare
// the equivalent bid64_* API when compiled with the same defines.
#include <cmath>
#include <iostream>

extern "C" {
unsigned long long __bid64_add(unsigned long long, unsigned long long, unsigned int, unsigned int*);
unsigned long long __bid64_mul(unsigned long long, unsigned long long, unsigned int, unsigned int*);
unsigned long long __bid64_from_string(char*, unsigned int, unsigned int*);
double __bid64_to_binary64(unsigned long long, unsigned int, unsigned int*);
}

static unsigned long long fromStr(const char* s) {
    unsigned int flags = 0;
    return __bid64_from_string(const_cast<char*>(s), 0, &flags);
}
static double toDouble(unsigned long long v) {
    unsigned int flags = 0;
    return __bid64_to_binary64(v, 0, &flags);
}

int main() {
    unsigned int flags = 0;
    unsigned long long volume = fromStr("1500.25");
    unsigned long long price = fromStr("2.0");
    unsigned long long notional = __bid64_mul(volume, price, 0, &flags);
    unsigned long long copy = __bid64_add(volume, fromStr("0"), 0, &flags);

    bool ok = std::fabs(toDouble(notional) - 3000.5) < 1e-9 &&
              std::fabs(toDouble(copy) - 1500.25) < 1e-9;
    std::cout << (ok ? "PASS: bid standalone (mul/add)\n" : "FAIL: bid standalone\n");
    return ok ? 0 : 1;
}
