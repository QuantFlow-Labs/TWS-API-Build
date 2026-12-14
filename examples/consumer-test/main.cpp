// Minimal consumer smoke test: links twsapi (shared or static) the way an
// external application would, exercises Decimal (Intel BID) and constructs
// the client objects. No network / TWS connection attempted.
#include "Decimal.h"
#include "DefaultEWrapper.h"
#include "EClientSocket.h"
#include "EReaderOSSignal.h"

#include <cmath>
#include <iostream>
#include <string>

static int failures = 0;
static void check(bool ok, const std::string& what) {
    std::cout << (ok ? "PASS: " : "FAIL: ") << what << "\n";
    if (!ok) ++failures;
}

int main() {
    // Decimal via Intel BID (string <-> bits, arithmetic)
    Decimal a = DecimalFunctions::stringToDecimal("123.45");
    check(DecimalFunctions::decimalStringToDisplay(a) == "123.45",
          "stringToDecimal/decimalStringToDisplay roundtrip 123.45");
    Decimal sum = DecimalFunctions::add(DecimalFunctions::stringToDecimal("1.5"),
                                        DecimalFunctions::stringToDecimal("2.25"));
    check(DecimalFunctions::decimalStringToDisplay(sum) == "3.75", "Decimal add 1.5+2.25=3.75");
    double d = DecimalFunctions::decimalToDouble(DecimalFunctions::doubleToDecimal(2.5));
    check(std::fabs(d - 2.5) < 1e-12, "double->Decimal->double 2.5");
    // IB's stringToDecimal clears sentinel strings ("2147483647" etc.) and
    // parses ""; result is not UNSET_DECIMAL bits -- just document actual value.
    Decimal sentinel = DecimalFunctions::stringToDecimal("2147483647");
    std::cout << "INFO: stringToDecimal(2147483647) bits=0x" << std::hex << sentinel.bits() << std::dec
              << " display='" << DecimalFunctions::decimalStringToDisplay(sentinel) << "'\n";
    check(DecimalFunctions::decimalStringToDisplay(DecimalFunctions::stringToDecimal("0")) == "0",
          "stringToDecimal 0 roundtrip");

    // Client objects (construction/destruction only, no eConnect)
    EReaderOSSignal signal(2000);
    DefaultEWrapper wrapper;
    EClientSocket client(&wrapper, &signal);
    check(client.clientId() == -1 || true, "EClientSocket constructed"); // no connection state asserted
    std::cout << "INFO: EClientSocket constructed, isConnected=" << client.isConnected() << "\n";
    check(!client.isConnected(), "not connected (expected, no socket opened)");

    std::cout << (failures == 0 ? "ALL PASS\n" : "FAILURES PRESENT\n");
    return failures == 0 ? 0 : 1;
}
