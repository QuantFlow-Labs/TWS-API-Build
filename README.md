# TWS API 1050.02 — C++ library (dynamisch + statisch linken)

Dit project bevat de **Interactive Brokers TWS API C++-client library**
(`twsapi`), gebouwd en klaar om in je eigen C++-applicatie te linken.
Er zijn twee varianten gebouwd, getest en geïnstalleerd:

| Variant | Installatiemap | Belangrijkste artefacten |
|---|---|---|
| **Dynamisch (SHARED)** | `install-shared\` | `bin\libtwsapi.dll`, `lib\twsapi.lib` (import-library) |
| **Statisch (STATIC)** | `install-static\` | `lib\libtwsapi.lib` (wordt volledig in je exe gelinkt) |

Beide varianten zijn x64, **Release**, **C++17** en gebruiken de dynamische
MSVC-C-runtime (`/MD`). Protobuf-versie: **5.29.5** (C++ 29.5) — de meegeleverde
gegenereerde `*.pb.cc/.h`-bestanden horen exact bij die versie.

## Inhoud van dit project

- `source\cppclient\client\` — de library-broncode (`EClientSocket`, `EReader`,
  `EWrapper`, `Decimal`, …) plus 200 gegenereerde protobuf-bestanden in
  `source\cppclient\client\protobuf\`.
- `install-shared\`, `install-static\` — de gebouwde libraries (“prefixes”),
  elk zelfstandig te gebruiken vanuit een eigen project.
- `third_party\libbid\x64\libbid.lib` — Intel BID-decimal-library (`/MD`),
  nodig door `Decimal.cpp`.
- `vcpkg.json` — vcpkg-manifest dat Protobuf 5.29.5 vastpint (voor herbouwen).
- `samples\Cpp\TestCppClient\` — IBKR-voorbeeldapplicatie (geen testsuite).
- `AGENTS.md` — technische aantekeningen over de build en de gemaakte fixes.

---

## 1. Vereisten

### Om tegen de meegeleverde libraries te linken

- Windows, **x64**
- Microsoft Visual Studio / MSVC (gebouwd met VS 2026, MSVC 19.52) of een
  andere MSVC-toolchain met dezelfde runtime
- **`/MD`-runtime** (`MultiThreadedDLL` / `MultiThreadedDebugDLL`) in je eigen
  project — zie “Veelgemaakte fouten” onderaan
- C++17 in je eigen project (`CMAKE_CXX_STANDARD 17`), omdat de headers en de
  protobuf-gencode dit vereisen
- CMake ≥ 3.16 (aanbevolen manier van linken, zie hieronder)

De meegeleverde builds zijn **Release**. Wil je Debug gebruiken, bouw de
library dan opnieuw in Debug (zie paragraaf 5) en koppel je app aan dezelfde
configuratie.

### Om zelf te herbouwen

- Visual Studio met C++-workload (op deze machine: VS 18/2026 Community)
- [vcpkg](https://github.com/Microsoft/vcpkg) (op deze machine: `C:\vcpkg`)
- Internet bij de eerste build (vcpkg downloadt dan Protobuf/abseil; ≈11 min
  per triplet, daarna via de binary cache)

---

## 2. Snelstart met CMake (aanbevolen)

Maak in je eigen project een `CMakeLists.txt` zoals hieronder. Linken via het
CMake-target `twsapi` is de enige ondersteunde manier — daarmee worden
automatisch alle transitieve dependencies meegenomen (protobuf, abseil,
`ws2_32`, threads en, voor de statische variant, de BID-library).

```cmake
cmake_minimum_required(VERSION 3.16)
project(mijn-app LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(twsapi REQUIRED)
add_executable(mijn-app main.cpp)
target_link_libraries(mijn-app PRIVATE twsapi)
```

Configureer met de gewenste variant (PowerShell, pad met spaties gequote):

```powershell
# Dynamisch linken:
cmake -S . -B build -A x64 -DCMAKE_PREFIX_PATH="$PWD\..\install-shared"

# Statisch linken:
cmake -S . -B build -A x64 -DCMAKE_PREFIX_PATH="$PWD\..\install-static"

cmake --build build --config Release
```

> **Let op:** meng de twee varianten nooit. Kies per project óf
> `install-shared` óf `install-static`.

### Runtime-vereisten per variant

| | Dynamisch (`install-shared`) | Statisch (`install-static`) |
|---|---|---|
| Te deployen DLL's | `libtwsapi.dll` + `libprotobuf.dll` + `abseil_dll.dll` uit `install-shared\bin\` (zet die map op `PATH` of kopieer ze naast je exe) | géén twsapi/protobuf-DLL's nodig |
| VC++-runtime | `MSVCP140.dll`/`VCRUNTIME140.dll` (via VC++ Redistributable of mee deployen) | idem (`/MD`-CRT blijft dynamisch) |
| Header-include | `#include "EClientSocket.h"` (plat, zie §4) | idem |

---

## 3. Structuur van een install-prefix

Elke install-map (`install-shared\` en `install-static\`) heeft dezelfde
indeling. Alleen de inhoud van `bin\` verschilt.

```
install-shared\                     install-static\
├─ bin\                             ├─ include\
│  ├─ libtwsapi.dll                 │  └─ twsapi\        ← alle headers (plat)
│  ├─ libprotobuf.dll               ├─ lib\
│  ├─ libprotobuf-lite.dll          │  ├─ libtwsapi.lib  ← statische library
│  ├─ libprotoc.dll                 │  ├─ libprotobuf.lib, absl_*.lib, …
│  └─ abseil_dll.dll                │  └─ cmake\twsapi\  ← CMake-config
├─ include\                         ├─ share\            ← protobuf/abseil-configs
│  └─ twsapi\                       ├─ debug\            ← debug-varianten van deps
│     ├─ EClientSocket.h            └─ tools\protobuf\protoc.exe
│     ├─ Decimal.h, …               (geen bin\: alles is statisch gelinkt)
│     └─ *.pb.h (200 bestanden)
├─ lib\
│  ├─ twsapi.lib                    ← import-library voor de DLL
│  ├─ libprotobuf.lib, absl_*.lib, …
│  └─ cmake\twsapi\twsapiConfig.cmake
├─ debug\                           ← debug-varianten van de dependencies
├─ share\                           ← CMake-configs van protobuf/abseil
└─ tools\protobuf\protoc.exe        ← bijpassende protoc (5.29.5)
```

---

## 4. Je eigen applicatie schrijven

### Basispatroon: wrapper, socket-client en reader-thread

Het IBKR-API-model: je subclasset `EWrapper` (of het kant-en-klare
`DefaultEWrapper`), geeft die aan een `EClientSocket`, en laat een `EReader`
de socket in een achtergrondthread uitlezen. Callbacks worden vervolgens in
het **hoofdthread-pad** afgehandeld via `waitForSignal()` + `processMsgs()`
(zie ook `samples\Cpp\TestCppClient\TestCppClient.cpp`).

```cpp
#include "Decimal.h"
#include "DefaultEWrapper.h"
#include "EClientSocket.h"
#include "EReader.h"
#include "EReaderOSSignal.h"

#include <iostream>
#include <string>

class MyWrapper : public DefaultEWrapper {
public:
    EClientSocket* client = nullptr;

    // Wordt aangeroepen zodra de handshake met TWS/Gateway klaar is.
    void connectAck() override {
        if (client && client->asyncEConnect()) {
            client->startApi();
        }
    }

    void nextValidId(int orderId) override {
        std::cout << "Eerste geldige order-id: " << orderId << "\n";
        if (client && !serverTimeRequested_) {
            serverTimeRequested_ = true;
            client->reqCurrentTime();           // voorbeeld-request
        }
    }

    void currentTime(long long time) override {
        std::cout << "Servertijd: " << time << "\n";
    }

    void error(int id, long long errorTimeMs, int errorCode,
               const std::string& errorString,
               const std::string& advancedOrderRejectJson) override {
        std::cerr << "Fout " << errorCode << " (id=" << id << "): "
                  << errorString << "\n";
    }

private:
    bool serverTimeRequested_ = false;
};

int main() {
    MyWrapper wrapper;
    EReaderOSSignal signal(2000);                       // 2000 ms timeout
    EClientSocket client(&wrapper, &signal);
    wrapper.client = &client;

    // 7497 = TWS paper trading. Zie "Verbinding maken" hieronder.
    if (!client.eConnect("127.0.0.1", 7497, 9001)) {
        std::cerr << "Verbinden mislukt\n";
        return 1;
    }

    EReader reader(&client, &signal);                   // gedeclareerd ná client:
    reader.start();                                     // wordt dus óók eerst vernietigd

    while (client.isConnected()) {
        signal.waitForSignal();
        reader.processMsgs();                           // dispatcht callbacks naar wrapper
    }

    client.eDisconnect();
    return 0;
}
```

Belangrijke punten:

- `nextValidId` moet je opslaan vóór je orders plaatst (dat is het startpunt
  van IBKR voor order-id's).
- Gebruik per gelijktijdige verbinding een **uniek `clientId`**.
- Vernietig de `EReader` vóór de `EClientSocket` (in het voorbeeld gebeurt dat
  automatisch door de declaratievolgorde).
- Voor alle request-methoden (`reqContractDetails`, `placeOrder`,
  `reqHistoricalData`, …) en bijbehorende callbacks: zie de voorbeelden in
  `samples\Cpp\TestCppClient\` (o.a. `ContractSamples.cpp`,
  `OrderSamples.cpp`, `MarketDataSamplesProto.cpp`).

### Decimal-wiskunde (BID)

Prijzen en hoeveelheden in de API gebruiken het type `Decimal` (64-bits
Intel BID-decimaal). Reken er altijd mee via `DecimalFunctions`:

```cpp
#include "Decimal.h"
#include <iostream>

Decimal a = DecimalFunctions::stringToDecimal("1.5");
Decimal b = DecimalFunctions::stringToDecimal("2.25");
Decimal som = DecimalFunctions::add(a, b);
std::cout << DecimalFunctions::decimalStringToDisplay(som) << "\n";  // 3.75
```

> Bekende IBKR-eigenaardigheid: `stringToDecimal("2147483647")` (en enkele
> andere sentinel-waarden) levert een lege weergave op in plaats van
> `UNSET_DECIMAL`. Houd hier rekening mee bij eigen sentinel-controles.

### Headers includen

Alle headers staan plat in `include\twsapi\` — er is geen submappen-configuratie
nodig:

```cpp
#include "EClientSocket.h"   // kern-client
#include "EWrapper.h"        // callback-interface (alle ~200 callbacks)
#include "DefaultEWrapper.h" // lege implementaties van alle callbacks
#include "Contract.h"        // contractdefinitie voor requests
#include "Order.h"           // orderdefinitie
#include "Decimal.h"         // decimale waarden
```

---

## 5. Verbinding maken met TWS / IB Gateway

De library praat via een socket met een draaiende **TWS** of **IB Gateway**.
Zonder zo'n proces kan er geen verbinding worden gemaakt.

1. Start TWS of IB Gateway en log in (test met een **paper account**).
2. Schakel de socket-API in: *Global Configuration → API → Settings →
   “Enable ActiveX and Socket Clients”* aanzetten en `127.0.0.1` toevoegen
   onder *Trusted IPs* (indien nodig).
3. Kies de juiste poort en een eigen client-id:

   | Omgeving | Poort |
   |---|---|
   | TWS, live | 7496 |
   | TWS, paper | 7497 |
   | IB Gateway, live | 4001 |
   | IB Gateway, paper | 4002 |

   (Controleer de poort altijd in de API-instellingen van je TWS/Gateway.)

4. Verbinden in code: `client.eConnect("127.0.0.1", 7497, 9001)`.

---

## 6. Handmatig linken zonder CMake (of vanuit Visual Studio)

Dit kan, maar wordt afgeraden — vooral de statische variant heeft veel
transitieve dependencies. Gebruik bij voorkeur CMake (§2).

**Include-pad:** `<prefix>\include\twsapi`

**Dynamisch** — extra dependencies in je project:
`install-shared\lib\twsapi.lib`, `install-shared\lib\libprotobuf.lib`, `ws2_32.lib`
(de protobuf/abseil-symbolen worden bij de dynamische variant via hun DLL's
opgelost).

**Statisch** — minimaal nodig:
`install-static\lib\libtwsapi.lib`, alle `libprotobuf*.lib`/`absl_*.lib`/
`utf8_range*.lib` uit `install-static\lib\`, `third_party\libbid\x64\libbid.lib`
en `ws2_32.lib`. Het CMake-target regelt deze volgorde automatisch.

> Let op: de geïnstalleerde statische configuratie verwijst naar de
> BID-library via een absoluut pad (`third_party\libbid\x64\libbid.lib` in
> deze map). Als je dit project verplaatst, hergeneer/bouw de library dan
> opnieuw (§7) of pas dat pad aan.

**Visual Studio-projectinstellingen (alternatief):**
*C/C++ → Additional Include Directories:* `<prefix>\include\twsapi`;
*Linker → Additional Dependencies:* zie hierboven; *Linker → Additional Library
Directories:* `<prefix>\lib`. Runtime: `/MD` (of `/MDd` voor Debug).

---

## 7. Zelf (opnieuw) bouwen

De stappen hieronder zijn exact de gevolgde route op deze machine
(PowerShell). Stap 3 (protobuf-payload kopiëren) is vereist: `cmake --install`
alleen is niet zelfstandig, omdat het `twsapi`-target zijn protobuf-dependencies
via de meegekopieerde CMake-configs oplost.

```powershell
$cmake = 'C:\Program Files\Microsoft Visual Studio\18\Community\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe'
$tc = 'C:\vcpkg\scripts\buildsystems\vcpkg.cmake'
# (Elke cmake ≥ 3.16 + vcpkg-toolchain werkt; bovenstaand pad is de
#  meegeleverde CMake van Visual Studio op deze machine.)

# git-safe-directory voor vcpkg (alleen nodig op deze machine):
git config --global --add safe.directory C:/vcpkg

# 1) Dynamische variant (protobuf als DLL's):
& $cmake -S . -B build-shared -G 'Visual Studio 18 2026' -A x64 -DBUILD_SHARED_LIBS=ON `
  -DCMAKE_TOOLCHAIN_FILE=$tc -DVCPKG_TARGET_TRIPLET=x64-windows `
  -DCMAKE_INSTALL_PREFIX="$PWD\install-shared"
& $cmake --build build-shared --config Release --parallel
& $cmake --install build-shared --config Release

# 2) Statische variant (protobuf statisch, /MD-CRT):
& $cmake -S . -B build-static -G 'Visual Studio 18 2026' -A x64 -DBUILD_SHARED_LIBS=OFF `
  -DCMAKE_TOOLCHAIN_FILE=$tc -DVCPKG_TARGET_TRIPLET=x64-windows-static-md `
  -DCMAKE_INSTALL_PREFIX="$PWD\install-static"
& $cmake --build build-static --config Release --parallel
& $cmake --install build-static --config Release

# 3) Protobuf/abseil-payload in dezelfde prefix kopiëren (per variant):
$src = 'build-shared\vcpkg_installed\x64-windows'   # statisch: build-static\...\x64-windows-static-md
$dst = 'install-shared'                              # statisch: install-static
Copy-Item "$src\bin\*.dll" "$dst\bin" -Force        # statisch triplet heeft geen DLL's; overslaan indien leeg
Copy-Item "$src\lib\*.lib" "$dst\lib" -Force
Copy-Item "$src\include\*" "$dst\include" -Recurse -Force
robocopy "$src\share" "$dst\share" /E | Out-Null    # exitcode 1/3 is oké
robocopy "$src\debug" "$dst\debug" /E | Out-Null    # absl/protobuf-targets verwijzen ook naar debug-varianten
robocopy "$src\tools" "$dst\tools" /E | Out-Null    # protoc.exe; vereist door protobuf-CMake-config
```

Opmerkingen:

- Het root-`vcpkg.json` pint Protobuf op **5.29.5** via een
  `builtin-baseline`. Wijzig die baseline niet zonder ook de gegenereerde
  `*.pb.*`-bestanden te regenereren met een passende `protoc` (de meegeleverde
  `protoc.exe` staat in `install-shared\tools\protobuf\`).
- Voor een Debug-build: verander `--config Release` in `--config Debug`
  (artefacten krijgen dan de postfix `d`, bijv. `libtwsapid.lib`). Installeer
  in dezelfde prefix; je app in Debug-configuratie pikt dan automatisch de
  debug-library op.
- Optioneel: `-DIBKR_BUILD_TESTCPPCLIENT=ON` bij de configure bouwt ook het
  IBKR-voorbeeldprogramma `TestCppClient` mee (zie §8).
- De meegeleverde `third_party\libbid\x64\libbid.lib` is al gebouwd (`/MD`,
  MSVC). Alleen opnieuw bouwen als je van architectuur/CRT wisselt; de
  exacte stappen staan in `AGENTS.md` (vanuit de Intel
  RDFPMathLib-bronnen, met `/MD` toegevoegd aan de makefile-flags).
- Omdat bronbestanden via `file(GLOB …)` worden verzameld: na het toevoegen
  of verwijderen van bronbestanden de configure-stap opnieuw uitvoeren.

---

## 8. Het IBKR-voorbeeldprogramma (TestCppClient)

`samples\Cpp\TestCppClient\` is een interactief demonstratieprogramma — geen
testsuite. Het verstuurt o.a. demo-orders; gebruik het **alleen met een paper
account** en een draaiende TWS/Gateway.

Bouwen kan met `-DIBKR_BUILD_TESTCPPCLIENT=ON` (zie §7), of open
`TestCppClient.sln` in Visual Studio. Starten:

```
TestCppClient.exe [host] [poort] [connectOptions]   # standaard 127.0.0.1:7496
```

---

## 9. Veelgemaakte fouten oplossen

| Symptoom | Oorzaak | Oplossing |
|---|---|---|
| `LNK2038: mismatch detected for 'RuntimeLibrary'` | CRT-mismatch (`/MT` vs `/MD`, of Debug/Release door elkaar) | Zet je project op dezelfde runtime als de library: **`/MD`** (Release) of `/MDd` (Debug). Nooit de dynamische en statische prefix mengen. |
| Runtime-crash bij het aanroepen van API-functies | Debug-exe met Release-DLL (of omgekeerd) | Gebruik overal dezelfde configuratie. De meegeleverde builds zijn Release; voor Debug de library in Debug herbouwen (§7). |
| “DLL niet gevonden” (`libtwsapi.dll`, `libprotobuf.dll`, `abseil_dll.dll`) | `install-shared\bin` niet op `PATH` en niet naast de exe | Zet `install-shared\bin` op `PATH` of kopieer de DLL's naast je exe (of gebruik de statische variant). |
| `0xC000007B` / “bad image” | 32-bits app tegen x64-library, of verkeerde configuratie | Bouw je app als **x64** en in dezelfde configuratie (Release) als de library. |
| 126× `LNK2019 … absl::lts_20250127 …` (statisch) | Handmatig gelinkt zonder de abseil-libraries, of oude CMake-config gebruikt | Gebruik `find_package(twsapi REQUIRED)` met de meegeleverde config (hersteld: `Protobuf CONFIG`). Handmatig: alle `absl_*.lib`, `utf8_range` en `libbid.lib` toevoegen. |
| `Could NOT find Protobuf (missing: Protobuf_PROTOC_EXECUTABLE)` | Alleen `lib\include` van een prefix gebruikt zonder `tools\`/`share\` | Gebruik de volledige meegeleverde prefix (§3/§7 stap 3), niet losse bestanden. |
| Verbinden lukt niet (`eConnect` → false) | TWS/Gateway draait niet, socket-API uitgeschakeld, verkeerde poort of ontbrekend Trusted IP | Zie §5. Controleer poort + client-id en of er elders al een verbinding met hetzelfde client-id actief is. |
| Linkfouten naar `__bid64_*` (statisch, handmatig) | `libbid.lib` niet meegelinkt | Voeg `third_party\libbid\x64\libbid.lib` toe aan je linker-invoer (via CMake gaat dit automatisch). |
| Protobuf-versiefouten na regenereren van `.proto` | `protoc`-versie ≠ 5.29.5 | Regenereren met de meegeleverde `install-shared\tools\protobuf\protoc.exe` (5.29.5), of niet regenereren en de meegeleverde gencode gebruiken (§7). |

---

## 10. Licenties en versie-informatie

- **IBKR TWS API**: GPL-3.0 (zie `LICENSE` en de headers in de bronbestanden).
  Controleer wat dit betekent voor je eigen applicatie/distributie; dit is
  geen juridisch advies.
- **Protobuf / abseil**: BSD-3-Clause / Apache-2.0 (zie `THIRD_PARTY_LICENSES\`).
- **Intel BID-library**: Intel-licentie, zie
  `third_party\libbid\INTEL_BID_LICENSE.txt`.
- Versies: TWS API **1050.02** (`API_VersionNum.txt`), Protobuf C++ **5.29.5**,
  C++-standaard **17**, platform **Windows x64**, runtime **/MD**, configuratie
  **Release** (Debug-build: zie §7).
