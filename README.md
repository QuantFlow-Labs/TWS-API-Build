# TWS-API-Build — TWS API 1050.02 C++ libraries (MSVC, MinGW en Linux)

Dit project bouwt de **Interactive Brokers TWS API C++-client library**
(`twsapi`) én de **Intel BID-decimal-library** (`bid`) uit meegeleverde
broncode, voor drie toolchains en telkens in een dynamische en statische
variant:

| Toolchain | Dynamisch | Statisch |
|---|---|---|
| MSVC (Visual Studio 2026) | `dist\msvc\x64\shared\1050.02\` | `dist\msvc\x64\static\1050.02\` |
| MinGW-w64 (GNU, MSYS2 UCRT64) | `dist\mingw\x64\shared\1050.02\` | `dist\mingw\x64\static\1050.02\` |
| Linux (gcc/clang, via vcpkg) | `dist/linux/x64/shared/1050.02/` | `dist/linux/x64/static/1050.02/` |

Elke install-map bevat de library, alle headers, de CMake-configbestanden
(`find_package(...)`) en de bijbehorende Protobuf/abseil-payload, zodat de
map als zelfstandige prefix in een eigen project te gebruiken is.

> Migratie vanaf de vorige layout: `install-shared\` → `dist\msvc\x64\shared\1050.02\`
> en `install-static\` → `dist\msvc\x64\static\1050.02\`. De oude mappen bestaan
> niet meer (optie “netjes verhuizen”, geen snelkoppelingen).

## Projectstructuur

```
TWS-API-Build/
├─ CMakeLists.txt                  # superproject (versie-keuze, BID, vendor)
├─ CMakePresets.json               # 6 presets: toolchain × shared/static
├─ cmake/
│  ├─ build-bid.cmake              # bouwt libbid uit broncode
│  ├─ bid-sources.cmake            # BID-bronlijst (uit Intels makefile)
│  ├─ twsapiConfig.cmake.in        # find_package(twsapi)-template
│  ├─ bidConfig.cmake.in           # find_package(bid)-template
│  └─ toolchains/
│     ├─ mingw64.cmake             # GNU-MinGW-toolchain (+ vcpkg-chain)
│     └─ vcpkg-chain.cmake         # vindt vcpkg-toolchain op elke machine
├─ vendor/
│  └─ tws-api/
│     └─ 1050.02/                  # IBKR-drop + onze CMake-overlay
│        ├─ source/cppclient/      # de library-broncode
│        ├─ source/proto/          # .proto-bestanden (bron voor protobuf)
│        └─ samples/Cpp/TestCppClient/
├─ third_party/
│  └─ IntelRDFPMathLib/            # Intel BID-broncode (LIBRARY/)
├─ patches/1050.02/                # platformspecific.patch + uitleg overlay
├─ examples/
│  ├─ consumer-test/               # rooktest tegen twsapi
│  └─ bid-test/                    # rooktest tegen losse bid-library
├─ scripts/
│  ├─ build-matrix.ps1             # Windows: MSVC + MinGW bouwen/testen
│  ├─ build-matrix.sh              # Linux: bouwen/testen
│  ├─ new-tws-version.ps1          # nieuwe TWS-versie droppen
│  └─ rename-project.ps1           # junction -> echte map TWS-API-Build (handstap)
├─ dist/                           # gebouwde install-prefixes per toolchain
└─ build/                          # CMake-build-trees per preset
```

## 1. Vereisten

### Om tegen de meegeleverde libraries te linken

- Platform/toolchain naar keuze: MSVC x64, MinGW-w64 x64 of Linux x64 —
  kies de map die bij je toolchain hoort; meng ze nooit.
- C++17 in je eigen project (headers + protobuf-gencode vereisen dit).
- MSVC: `/MD`-runtime (`MultiThreadedDLL`/`MultiThreadedDebugDLL`) —
  standaard in Visual Studio-projecten; zie “Veelgemaakte fouten”.
- CMake ≥ 3.25 voor de presets in dit project (preset-schema 6);
  linken kan ook met alleen `find_package` vanaf CMake 3.16 (zie §2).

De meegeleverde builds zijn **Release**. Voor Debug dezelfde library in
Debug-configuratie herbouwen (§6) en je app in dezelfde configuratie linken.

### Om zelf te herbouwen

- MSVC: Visual Studio met C++-workload (gebouwd met VS 2026/MSVC 19.52).
- MinGW: GNU MinGW-w64 via MSYS2 (op deze machine geïnstalleerd in de
  UCRT64-omgeving, `C:\msys64\ucrt64\bin`, gcc 16.2). LLVM-MinGW
  (clang + `ld.lld`) werkt **niet** voor protobuf: `ld.lld` synthetiseert de
  `__start_pb_defaults`-symbolen niet die protobuf nodig heeft.
- Linux: gcc of clang + CMake + vcpkg (`VCPKG_ROOT` gezet).
- [vcpkg](https://github.com/Microsoft/vcpkg) — het root-`vcpkg.json` pint
  Protobuf op **5.29.5** via een `builtin-baseline`; per build-tree wordt de
  juiste triplet automatisch geïnstalleerd (≈11 min de eerste keer per
  triplet, daarna binary-cache).
- Internet bij de eerste build (vcpkg downloadt Protobuf/abseil-bronnen).

Beide libraries (twsapi én bid) worden uit broncode gebouwd; er is geen
vooraf gebouwde binary meer nodig. De Intel BID-broncode staat vendored in
`third_party\IntelRDFPMathLib\` (zie §7, “libbid bijwerken”).

---

## 2. Snelstart met CMake (aanbevolen)

Linken via de CMake-targets is de enige ondersteunde manier — daarmee worden
automatisch alle transitieve dependencies meegenomen (protobuf, abseil,
`ws2_32`, threads en de BID-library).

```cmake
cmake_minimum_required(VERSION 3.16)
project(mijn-app LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(twsapi REQUIRED)     # dynamisch of statisch, afhankelijk van CMAKE_PREFIX_PATH
add_executable(mijn-app main.cpp)
target_link_libraries(mijn-app PRIVATE twsapi)
```

Configureer met de prefix die bij je toolchain + variant hoort
(voorbeeld voor dit project, Windows/PowerShell):

```powershell
# MSVC dynamisch:
cmake -S . -B build -A x64 -DCMAKE_PREFIX_PATH="$PWD\..\dist\msvc\x64\shared\1050.02"
# MSVC statisch:
cmake -S . -B build -A x64 -DCMAKE_PREFIX_PATH="$PWD\..\dist\msvc\x64\static\1050.02"
# MinGW dynamisch (MinGW Makefiles-generator + toolchain):
cmake -S . -B build -G "MinGW Makefiles" -DCMAKE_BUILD_TYPE=Release `
  -DCMAKE_TOOLCHAIN_FILE="$PWD\..\cmake\toolchains\mingw64.cmake" `
  -DCMAKE_PREFIX_PATH="$PWD\..\dist\mingw\x64\shared\1050.02"
cmake --build build --config Release   # --config alleen nodig bij multi-config (VS)
```

### Alleen de BID-library gebruiken (bijv. volumeberekeningen)

De Intel BID-library is een zelfstandig installeerbaar package in exact
dezelfde prefixen:

```cmake
find_package(bid REQUIRED)
target_link_libraries(mijn-volume-app PRIVATE bid)   # targetnaam: bid (alias IntelDFP::bid in-tree)
```

De publieke headers staan in `<prefix>\include\bid\` (o.a. `bid_functions.h`);
de ABI die `twsapi` intern gebruikt (`__bid64_add`, `__bid64_from_string`, …)
is dezelfde als in `source\cppclient\client\Decimal.cpp`. Zie
`examples\bid-test\main.cpp` voor een rekenvoorbeeld (volume × prijs).

Met de headers direct rekenen (geverifieerd op MSVC én MinGW — de
include-volgorde is verplicht: eerst `bid_conf.h`, dan `bid_functions.h`):

```cpp
#include "bid_conf.h"
#include "bid_functions.h"
#include <cmath>

unsigned int flags = 0;
BID_UINT64 volume  = bid64_from_string(const_cast<char*>("1500.25"), 0, &flags);
BID_UINT64 prijs   = bid64_from_string(const_cast<char*>("2.0"), 0, &flags);
BID_UINT64 notional = bid64_mul(volume, prijs, 0, &flags);
double waarde = bid64_to_binary64(notional, 0, &flags);   // 3000.5
```

Zonder de BID-headers kan ook: declareer de `__bid64_*`-functies zelf
(`extern "C"`) zoals in `examples\bid-test\main.cpp` en in IBKR’s
`Decimal.cpp` gebeurt.

### Runtime-vereisten per variant

| | Dynamisch | Statisch |
|---|---|---|
| Te deployen DLL's | Alle DLL's uit `<prefix>\bin\` (`libtwsapi.dll`, `libprotobuf.dll`, de abseil-DLL's), plus de runtime-DLL's van je toolchain (MSVC: VC++-redistributable; MinGW: `libstdc++-6.dll`, `libgcc_s_seh-1.dll`, `libwinpthread-1.dll` uit de MinGW-`bin\` van je MSYS2-UCRT64-installatie) | géén twsapi-/protobuf-DLL's; de toolchain-runtime blijft wel nodig — MSVC: de `/MD`-CRT (`MSVCP140`/`VCRUNTIME140` of redistributable); MinGW-static: alsnog `libstdc++-6.dll`, `libgcc_s_seh-1.dll` en `libwinpthread-1.dll` uit de MinGW-`bin\` (geverifieerd met `objdump -p`) |
| Linux | gedeelde libs in `<prefix>/lib`, `LD_LIBRARY_PATH` wijst erheen of rpath | alleen de systeem-C-runtime blijft over |

### Zonder CMake (handmatig linken)

Kan, maar wordt afgeraden — de statische variant heeft veel transitieve
dependencies. Als het toch moet:

- **Include-dir:** `<prefix>\include\twsapi` (en `<prefix>\include\bid` voor BID).
- **Dynamisch:** link tegen de import-library in `<prefix>\lib\`
  (MSVC: `twsapi.lib`; MinGW: `libtwsapi.dll.a`) plus `ws2_32.lib`;
  deploy alle DLL’s uit `<prefix>\bin\` (§2, runtime-tabel).
- **Statisch:** link tegen `libtwsapi` + **`libbid`** + alle
  `libprotobuf*`/`absl_*`/`utf8_range*`-libraries uit dezelfde `<prefix>\lib\`
  in één linker-invoer, plus `ws2_32`. De volgorde en volledigheid hiervan
  regelt het CMake-target automatisch — vandaar de aanbeveling.
- **Visual Studio-project:** *Additional Include Directories* →
  `<prefix>\include\twsapi`; *Additional Library Directories* → `<prefix>\lib`;
  runtime `/MD` (of `/MDd` voor Debug).

---

## 3. Structuur van een install-prefix (`dist\...\1050.02\`)

```
<prefix>\
├─ bin\                        # (alleen dynamisch) libtwsapi.dll + protobuf/abseil-DLL's
├─ include\
│  ├─ twsapi\                  # alle TWS-API-headers, plat (EClientSocket.h, Decimal.h, *.pb.h, …)
│  └─ bid\                     # Intel BID-headers (bid_functions.h, …)
├─ lib\
│  ├─ libtwsapi.lib/.a         # twsapi (import- of statische library)
│  ├─ libbid.lib/.a            # Intel BID
│  ├─ libprotobuf.lib/.a, absl_*.lib/.a, …
│  └─ cmake\
│     ├─ twsapi\twsapiConfig.cmake (+ targets/version)
│     └─ bid\bidConfig.cmake (+ targets/version)
├─ share\                      # CMake-configs van protobuf/abseil (nodig voor find_package)
├─ debug\                      # debug-varianten van de dependencies
└─ tools\protobuf\protoc.exe   # bijpassende protoc 5.29.5 (Windows-builds)
```

> Nooit losse bestanden uit een prefix kopiëren — `find_package(twsapi)`
> heeft de volledige map nodig (`share\`, `debug\` en `tools\` horen erbij).

Artefactnamen per toolchain (allemaal in `lib\`, behalve de DLL’s in `bin\`):

| | MSVC | MinGW (GNU) | Linux |
|---|---|---|---|
| Dynamisch | `bin\libtwsapi.dll`, `lib\twsapi.lib` | `bin\libtwsapi.dll`, `lib\libtwsapi.dll.a` | `lib\libtwsapi.so` |
| Statisch | `lib\libtwsapi.lib` | `lib\libtwsapi.a` | `lib\libtwsapi.a` |
| BID (altijd statisch) | `lib\libbid.lib` | `lib\libbid.a` | `lib\libbid.a` |

Debug-artefacten krijgen de postfix `d` (bijv. `libtwsapid.lib` en
`libbidd.lib`/`libbidd.a`). Gebruik bij voorkeur gewoon het CMake-target,
dan hoef je hier nooit op te letten.

---

## 4. Je eigen applicatie schrijven

### Basispatroon: wrapper, socket-client en reader-thread

Het IBKR-API-model: subclass `EWrapper` (of het kant-en-klare
`DefaultEWrapper`), geef die aan een `EClientSocket`, en laat een `EReader`
de socket in een achtergrondthread uitlezen. Callbacks worden in het
**hoofdthread-pad** afgehandeld via `waitForSignal()` + `processMsgs()`
(zie ook `vendor\tws-api\1050.02\samples\Cpp\TestCppClient\TestCppClient.cpp`).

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

- `nextValidId` moet je opslaan vóór je orders plaatst.
- Gebruik per gelijktijdige verbinding een **uniek `clientId`**.
- Vernietig de `EReader` vóór de `EClientSocket` (in het voorbeeld gebeurt
  dat automatisch door de declaratievolgorde).
- Voor alle request-methoden en callbacks: zie de voorbeelden in
  `vendor\tws-api\1050.02\samples\Cpp\TestCppClient\`
  (`ContractSamples.cpp`, `OrderSamples.cpp`, `MarketDataSamplesProto.cpp`).

### Decimal-wiskunde (BID)

Prijzen en hoeveelheden gebruiken het type `Decimal` (64-bits Intel
BID-decimaal, 16 cijfers precies). Reken er altijd mee via
`DecimalFunctions`:

```cpp
#include "Decimal.h"
#include <iostream>

Decimal a = DecimalFunctions::stringToDecimal("1.5");
Decimal b = DecimalFunctions::stringToDecimal("2.25");
Decimal som = DecimalFunctions::add(a, b);
std::cout << DecimalFunctions::decimalStringToDisplay(som) << "\n";  // 3.75
```

Buiten de TWS API om kun je `libbid` ook direct gebruiken (zie §2,
`find_package(bid)`) — bijvoorbeeld voor volumeberekeningen met
`__bid64_add`/`__bid64_mul`/`__bid64_from_string`/`__bid64_to_binary64`,
of met de `bid64_*`-API uit `bid_functions.h`.

> Bekende IBKR-eigenaardigheid: `stringToDecimal("2147483647")` (en enkele
> andere sentinel-waarden) levert een lege weergave op in plaats van
> `UNSET_DECIMAL`. Houd hier rekening mee bij eigen sentinel-controles.

### Headers includen

Alle headers staan plat in `include\twsapi\`:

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

## 6. Zelf (opnieuw) bouwen

Het superproject in de root kiest de vendor-versie via
`-DTWSAPI_VERSION=…` (standaard **hardcoded `1050.02`** in de root-
`CMakeLists.txt` — er wordt niets automatisch gedetecteerd) en bouwt eerst
de `bid`-library uit `third_party\IntelRDFPMathLib\`, daarna `twsapi` uit
`vendor\tws-api\<versie>\`. Wie een nieuwere drop neerzet, moet de pins
meebewerken (§7 — checklist onderaan die paragraaf).

Het matrixscript is **incrementeel**: ongewijzigde bronbestanden worden
niet opnieuw gecompileerd. Voor een echt schone rebuild roep je eerst de
betreffende build-tree weg (`build\<preset>\`, inclusief `vcpkg_installed\`
— vcpkg bouwt protobuf dan opnieuw per triplet, traag) of alleen de
CMake-cache (`CMakeCache.txt` + `CMakeFiles\`, zie §9 bij hernoemde
projectmap), en draai je daarna het script opnieuw.

### Windows (MSVC + MinGW) — matrixscript

```powershell
.\scripts\build-matrix.ps1                                  # MSVC + MinGW, shared+static, incl. verificatie
.\scripts\build-matrix.ps1 -Toolchains msvc                 # alleen MSVC
.\scripts\build-matrix.ps1 -Toolchains mingw -Linkages shared
```

Het script configureert per preset (`CMakePresets.json`: `msvc-shared`,
`msvc-static`, `mingw-shared`, `mingw-static`), bouwt parallel, installeert
naar `dist\…`, kopieert de vcpkg-payload (`bin/lib/include/share/debug/tools`)
ernaast en verifieert vervolgens `examples\consumer-test` én
`examples\bid-test` tegen elke install. Einde met `ALL PASS` of exitcode ≠ 0.

Losse presets kan ook — maar kopieer daarna wél de vcpkg-payload ernaast,
anders is de prefix onbruikbaar (§3):

```powershell
cmake --preset msvc-shared
cmake --build --preset msvc-shared --parallel
cmake --install build\msvc-shared --config Release

# payload-kopie (analoog aan Copy-Payload in scripts\build-matrix.ps1):
$preset = 'msvc-shared'; $triplet = 'x64-windows'; $dst = 'dist\msvc\x64\shared\1050.02'
Copy-Item "build\$preset\vcpkg_installed\$triplet\bin\*" "$dst\bin" -Force
Copy-Item "build\$preset\vcpkg_installed\$triplet\lib\*" "$dst\lib" -Force
robocopy "build\$preset\vcpkg_installed\$triplet\include" "$dst\include" /E
robocopy "build\$preset\vcpkg_installed\$triplet\share"   "$dst\share"   /E
robocopy "build\$preset\vcpkg_installed\$triplet\debug"   "$dst\debug"   /E
robocopy "build\$preset\vcpkg_installed\$triplet\tools"   "$dst\tools"   /E
```

Op Linux is dat `cp -a build/<preset>/vcpkg_installed/<triplet>/{lib,bin,include,share,debug,tools}` naar de prefix (zo doet `scripts\build-matrix.sh` het). Robocopy-uitgangscodes 0–7 zijn normaal; pas > 7 is een echte fout.

### MinGW installeren (eenmalig, op deze Windows-machine al gedaan)

Gebruik de **UCRT64**-omgeving van MSYS2 (GNU gcc — LLVM-MinGW werkt niet
voor protobuf, zie §1). Open een “MSYS2 UCRT64”-shell en installeer:

```bash
pacman -S --noconfirm mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-make mingw-w64-ucrt-x86_64-ninja
```

Resultaat: `C:\msys64\ucrt64\bin\gcc.exe` (hiermee gebouwd: gcc 16.2.0).
Gebruik bewust **niet** de `mingw64`-omgeving: die heeft hier een
pakketconflict (`gcc-libs` vs nieuwe `libgcc`-splitsing) dat een volledige
`-Syu` zou vereisen. Het matrixscript en de toolchain-file zoeken de
UCRT64-`bin` eerst en zetten die ook op `PATH` voor vcpkg’s
compiler-detectie.

### Linux (andere machine)

Prerequisites op de Linux-machine:

```bash
sudo apt-get update
sudo apt-get install -y build-essential cmake git curl zip unzip tar pkg-config
cmake --version            # ≥ 3.25 nodig voor de presets (schema 6)

git clone https://github.com/Microsoft/vcpkg.git ~/vcpkg
~/vcpkg/bootstrap-vcpkg.sh
export VCPKG_ROOT=~/vcpkg
```

Daarna in dit project:

```bash
./scripts/build-matrix.sh    # linux-shared + linux-static, incl. verificatie
```

Verwachte output: beide varianten onder `dist/linux/x64/<variant>/<versie>/`
en op het einde `ALL PASS`. Het script stelt `LD_LIBRARY_PATH` zelf in voor
de consumer-runs van de gedeelde variant.

De Linux-presets (`linux-shared`, `linux-static`) zijn via een
host-conditie alleen op Linux zichtbaar. Standaard wordt op Linux de
protobuf-code **geregenereerd** in de build-tree
(`-DTWSAPI_GEN_PROTOBUF`, standaard AAN op Linux) omdat de meegeleverde
Windows-gencode niet bij de Linux-protobuf hoort; bron van waarheid is
`vendor\tws-api\<versie>\source\proto\*.proto`.

### Handmatig per preset (referentie)

| Preset | Generator | vcpkg-triplet | Prefix |
|---|---|---|---|
| `msvc-shared` | Visual Studio 18 2026 (x64) | `x64-windows` | `dist\msvc\x64\shared\<versie>\` |
| `msvc-static` | Visual Studio 18 2026 (x64) | `x64-windows-static-md` | `dist\msvc\x64\static\<versie>\` |
| `mingw-shared` | MinGW Makefiles | `x64-mingw-dynamic` | `dist\mingw\x64\shared\<versie>\` |
| `mingw-static` | MinGW Makefiles | `x64-mingw-static` | `dist\mingw\x64\static\<versie>\` |
| `linux-shared` | Unix Makefiles | `x64-linux` | `dist/linux/x64/shared/<versie>/` |
| `linux-static` | Unix Makefiles | `x64-linux-release` | `dist/linux/x64/static/<versie>/` |

Opmerkingen:

- `cmake --install` alleen is **niet** zelfstandig: de geïnstalleerde
  library verwijst naar de protobuf/abseil-CMake-configs uit de
  vcpkg-payload. Kopieer die payload er altijd naast (zie hierboven) of
  gebruik het matrixscript, dat dit automatisch doet. Zonder `share\`,
  `debug\` en `tools\` faalt `find_package(twsapi)` bij consumers.
- Voor Debug: bouw met `--config Debug` en installeer in dezelfde prefix;
  artefacten krijgen dan de postfix `d` (bijv. `libtwsapid.lib` bij MSVC-statisch).
- Optioneel: `-DTWSAPI_BUILD_TESTCPPCLIENT=ON` bouwt ook het IBKR-demoprogramma.
- Omdat bronbestanden via `file(GLOB …)` worden verzameld: na het toevoegen
  of verwijderen van bronbestanden de configure-stap opnieuw uitvoeren.
- De presets op deze Windows-machine wijzen naar `C:\vcpkg`; op een andere
  machine lost `cmake\toolchains\vcpkg-chain.cmake` de toolchain op via
  `-DTWSAPI_VCPKG_CHAIN=…`, `$VCPKG_ROOT` of `.\vcpkg\`.
- De MSVC-presets gebruiken de generatornaam van Visual Studio 2026
  (`Visual Studio 18 2026`). Op een machine met een andere VS-versie pas je
  die naam aan (bijv. `Visual Studio 17 2022`) — dat kan ook in een
  `CMakeUserPresets.json` naast dit bestand, dan blijft het project-bestand
  ongewijzigd.

### CMake-opties (belangrijkste)

| Optie | Standaard | Betekenis |
|---|---|---|
| `TWSAPI_VERSION` | `1050.02` | Vendor-versie onder `vendor\tws-api\` die gebouwd wordt. |
| `TWSAPI_VENDOR_DIR` | afgeleid van `TWSAPI_VERSION` | Expliciet pad naar de vendor-drop (overschrijft vorige). |
| `BUILD_SHARED_LIBS` | via preset | AAN = gedeelde `twsapi`, UIT = statische. De `bid`-library is altijd statisch. |
| `TWSAPI_GEN_PROTOBUF` | AAN op Linux, UIT elders | Regenereer protobuf-code uit `source\proto\*.proto` in de build-tree i.p.v. de meegeleverde gencode te gebruiken. |
| `TWSAPI_BUILD_BID` | AAN | AAN = libbid uit vendored broncode bouwen. UIT = terugvallen op een vooraf gebouwde libbid (`third_party\libbid\`). |
| `BID_DROP_DIR` | `third_party\IntelRDFPMathLib` | Map met de Intel BID-broncode (`LIBRARY\src\` eronder). |
| `TWSAPI_BID_LIBRARY` | — | Alleen bij fallback: pad naar een vooraf gebouwde `libbid.lib`/`.a`. |
| `TWSAPI_BUILD_TESTCPPCLIENT` (alias `IBKR_BUILD_TESTCPPCLIENT`) | UIT | Bouw ook het IBKR-demoprogramma. |
| `VCPKG_TARGET_TRIPLET` | via preset | vcpkg-triplet (zie preset-tabel hierboven). |
| `TWSAPI_VCPKG_CHAIN` | — | Pad naar `vcpkg.cmake` waarmee de MinGW-toolchain de vcpkg-toolchain ketent. |
| `CMAKE_MSVC_RUNTIME_LIBRARY` | triplet-afhankelijk | MSVC-CRT-keuze; standaard `/MD` via de MSVC-triplets. Wijkt alleen af als je hele project bewust `/MT` gebruikt — dan ook alle triplets statisch kiezen. |
| `CMAKE_INSTALL_PREFIX` | via preset (`dist\…`) | Waar de install komt te staan. |

### Verificatiestatus

Geen unit-tests in dit project; verificatie = per toolchain×variant de
voorbeelden `examples\consumer-test` (twsapi) en `examples\bid-test`
(losse libbid) configureer+link+run, zoals `build-matrix` dat doet.

| Toolchain | Shared | Static | Opmerking |
|---|---|---|---|
| MSVC x64 (VS 2026) | ✅ PASS | ✅ PASS | Opnieuw geverifieerd 2026-12-14. Statische exe importeert geen twsapi/protobuf-DLL’s (`dumpbin`). |
| MinGW x64 (GNU UCRT64 gcc 16.2) | ✅ PASS | ✅ PASS | Opnieuw geverifieerd 2026-12-14. Statische exe importeert geen twsapi/protobuf-DLL’s, wél nog libstdc++/libgcc/winpth (`objdump`). LLVM-MinGW: ❌ werkt niet (`ld.lld`/`__start_pb_defaults`). |
| Linux x64 | ⏳ script klaar | ⏳ script klaar | Nog te draaien op de Linux-machine: `./scripts/build-matrix.sh` moet eindigen met `ALL PASS`. |

---

## 7. Nieuwe TWS API-versie droppen

Zo maak je van een nieuwe IBKR-drop gebouwde libraries. Er zijn twee
routes: het PowerShell-script (Windows, aanbevolen) en handmatig (nodig op
Linux, waar geen PowerShell-script draait). Het eindresultaat is in beide
gevallen gelijk: een nieuwe map `vendor\tws-api\<versie>\` met de
overlay eroverheen, bijgewerkte pins, en daarna een volledige
matrixbuild (§6) die `dist\…\<versie>\` vult en eindigt met `ALL PASS`.

1. Pak de gedownloade IBKR-drop uit naar een tijdelijke map en controleer
   de structuur: `source\cppclient\client\`, `source\proto\`,
   `samples\Cpp\TestCppClient\` en `API_VersionNum.txt` (daarin staat de
   exacte versie, bijv. `API_Version=1051.00` — gebruik die als
   `<versie>` hieronder en als mapnaam).

2. **Windows-route** — draai in dit project:

   ```powershell
   .\scripts\new-tws-version.ps1 -Version 1051.00 -DropPath C:\temp\tws-api-1051 -UpdatePins
   ```

   Het script kopieert `source\`, `samples\`, `API_VersionNum.txt` en
   (indien aanwezig) `LICENSE`, `NOTICE`, `THIRD_PARTY_LICENSES` naar
   `vendor\tws-api\1051.00\`, kopieert de drie overlay-CMakebestanden van
   de vorige versie eroverheen, past `patches\<vorige-versie>\platformspecific.patch`
   toe (of kopieert de gepatchte header als fallback), detecteert de
   protobuf-gencodeversie uit de eerste `*.pb.h`-header en stelt de
   passende vcpkg-baseline voor. Met `-UpdatePins` worden ook de
   `builtin-baseline` in `vcpkg.json`, de install-prefixes in
   `CMakePresets.json` en de standaardversie in de root-`CMakeLists.txt`
   bijgewerkt (controleer die diffs altijd — zie stap 4).

   **Linux-/handmatige route** (zelfde resultaat, vanuit de projectroot):

   ```bash
   NIEUW=1051.00; OUD=1050.02; DROP=/pad/naar/uitgepakte/drop
   mkdir -p vendor/tws-api/$NIEUW
   cp -a $DROP/source $DROP/samples vendor/tws-api/$NIEUW/
   cp -a $DROP/API_VersionNum.txt vendor/tws-api/$NIEUW/
   for f in LICENSE NOTICE THIRD_PARTY_LICENSES; do
     [ -e $DROP/$f ] && cp -a $DROP/$f vendor/tws-api/$NIEUW/
   done
   # overlay-CMakebestanden van de vorige versie:
   cp vendor/tws-api/$OUD/CMakeLists.txt vendor/tws-api/$NIEUW/
   cp vendor/tws-api/$OUD/source/cppclient/client/CMakeLists.txt \
      vendor/tws-api/$NIEUW/source/cppclient/client/
   [ -d vendor/tws-api/$NIEUW/samples/Cpp/TestCppClient ] && \
     cp vendor/tws-api/$OUD/samples/Cpp/TestCppClient/CMakeLists.txt \
        vendor/tws-api/$NIEUW/samples/Cpp/TestCppClient/
   # platformspecific.h-patch (paden zijn relatief aan de versiemap):
   git -C vendor/tws-api/$NIEUW apply --check $PWD/patches/$OUD/platformspecific.patch \
     && git -C vendor/tws-api/$NIEUW apply $PWD/patches/$OUD/platformspecific.patch
   ```

   Past de patch niet schoon (IBKR heeft de header gewijzigd), kopieer dan
   de gepatchte header van de vorige versie over `platformspecific.h` en
   bekijk het verschil extra zorgvuldig in stap 3.

3. Review wat er tussen versies is veranderd. Let op: `git diff` toont
   niets voor een nieuwe, nog untracked map — vergelijk daarom gericht:
   - `…\<nieuw>\source\cppclient\client\platformspecific.h` versus de
     vorige versie: het verschil mag **alleen** de patch zijn
     (`TWSAPI_BUILDING_DLL`/`TWSAPI_USING_DLL`, zie
     `patches\<oud>\README.md`).
   - Bestandslijsten `client\*.cpp`, `client\protobuf\*.pb.h/.cc` en
     `source\proto\*.proto` oud vs. nieuw: `file(GLOB …)` pikt nieuwe
     bestanden automatisch op bij de volgende configure, maar verwijderde/
     hernoemde bestanden kunnen de overlay-CMake verwachten.
   - De drie overlay-`CMakeLists.txt`: veronderstellen de oude
     bestandsindeling; bij IBKR-wijzigingen aanpassen.

4. Werk de pins bij (het script doet stap a+b grotendeels; handmatig alles):
   a. Root-`CMakeLists.txt`: standaardwaarde van `TWSAPI_VERSION`.
   b. `CMakePresets.json`: het versie-deel van alle zes
      `CMAKE_INSTALL_PREFIX`-waarden.
   c. `vcpkg.json`: `builtin-baseline` op de commit waar protobuf ==
      de gencodeversie van de drop (het script zoekt die op) **én**
      `version-string` handmatig op de nieuwe versie zetten.
   d. Deze README: versie/opties in §6–§10 (§10-versieregel, paden met
      `<versie>`, verificatietabel) en `AGENTS.md` op de nieuwe versie
      zetten.
   Zonder deze sync installeren de presets naar de oude
   versie-prefix terwijl de matrixscripts de versie afleiden uit de
   laatst-gesorteerde map onder `vendor\tws-api\` — payload en
   verificatie belanden dan in een andere `dist\`-map dan de library.

5. Bouw en verifieer alles: `.\scripts\build-matrix.ps1` (Windows) resp.
   `./scripts/build-matrix.sh` (Linux). Verwijder vóór de configure oude
   `build\`-trees als de vcpkg-baseline is gewijzigd of de projectmap is
   verplaatst/hernoemd (anders cache-mismatch, zie §9); `vcpkg_installed\`
   zit per build-tree, dus een nieuwe baseline vereist verse trees.
   Verwacht per toolchain×variant een map
   `dist\<toolchain>\x64\<variant>\<nieuw>\` met o.a. `lib\cmake\twsapi\`
   en `tools\protobuf\protoc` erin, en eindoordeel `ALL PASS`
   (consumer-test + bid-test per variant). `TestCppClient` is nooit
   onderdeel van deze poort (§8).

IBKR wijzigt de protobuf-versie soms mee met een nieuwe API-versie; als de
gegenereerde code in de drop een andere versie meldt dan de gepinde, óf
de baseline uit stap 4c op de gedetecteerde gencodeversie zetten (en
build-trees vernieuwen), óf met `-DTWSAPI_GEN_PROTOBUF` (standaard AAN op
Linux) de code uit `source\proto\*.proto` genereren met de protoc van de
triplet. Meng nooit gencode van de ene protobuf-versie met headers/libs
van een andere.

### libbid bijwerken

1. Vervang de map `third_party\IntelRDFPMathLib\` door een nieuwere Intel
   RDFP Math Library-download (zelfde indeling: `LIBRARY\src\`,
   `LIBRARY\makefile.mak`, en behoud `eula.txt`).
2. Vergelijk de kernbronnen: `cmake\bid-sources.cmake` bevat de 226
   `BID_OBJS`-bestanden uit Intels `makefile.mak` (instructie bovenaan dat
   bestand: parse de `BID_OBJS`-regels — zoek op `BID_OBJS` in plaats van
   vaste regelnummers, die kunnen per release schuiven). Alleen als er
   bestanden bij zijn gekomen, verdwenen of hernoemd zijn, regenereer je
   die lijst. De FLOAT128/FLOAT53 `dpml_*`-helpers blijven bewust
   uitgesloten (meerdere keren gecompileerd met verschillende defines;
   zie de header van `cmake\build-bid.cmake`).
3. Wijzig de compile-defines in `cmake\build-bid.cmake` niet, tenzij de
   nieuwe Intel-release of IBKR's `Intel_lib_build.txt` dat voorschrijft:
   `DECIMAL_CALL_BY_REFERENCE=0`, `DECIMAL_GLOBAL_ROUNDING=0`,
   `DECIMAL_GLOBAL_EXCEPTION_FLAGS=0`, `USE_COMPILER_F128/F80_TYPE=0`,
   plus `WINDOWS`/`LINUX` per platform.
4. Bouw en verifieer alles (§6): `bid-test` **én** `consumer-test` (die
   via `Decimal` dezelfde `__bid64_*`-ABI gebruikt) moeten per
   toolchain×variant `PASS` geven. Komen er linkfouten naar ontbrekende
   symbolen, controleer dan of een kernbestand uit de nieuwe release
   ontbreekt in `cmake\bid-sources.cmake`.

Let op: op GNU-platforms (MinGW/Linux) worden `bid_fegetexceptflag.c` en
`bid_fesetexceptflag.c` uitgesloten — Intels `fexcept_t`-typedef botst daar
met de systeem-`<fenv.h>`. Niets anders in BID verwijst naar die twee
symbolen; op MSVC worden ze wel meegebouwd.

### Projectmap verplaatsen of hernoemen

De projectmap heet inmiddels `TWS-API-Build` (host: `D:\Users\andre\Projects\TWS-API-Build`).
Verplaats/hernoem je hem ooit nog eens, doe dat dan alleen op de
hostmachine, met Visual Studio en OpenCode gesloten, en **nooit** met een
cross-drive `Move-Item` (dat kopieert en verwijdert en loopt halverwege
stuk op vergrendelde `.git`-bestanden). `scripts\rename-project.ps1` doet
een veilige sibling-rename (zelfde map) en abort in een OpenCode-sandbox;
de Verkenner-manier (map hernoemen, apps gesloten) is hetzelfde.

**Verplicht na elke verplaatsing/hernoeming:** verwijder per build-tree
`CMakeCache.txt` + `CMakeFiles\` onder `build\` (de `vcpkg_installed\`
mag blijven staan) — of verwijder de hele `build\`-boom. Anders faalt de
configure met “*CMakeCache.txt directory … is different than the directory
… where CMakeCache.txt was created*” (op 2026-12-14 zo ervaren na de
hernoeming naar `TWS-API-Build`). Daarna minimaal één variant opnieuw
bouwen als regressiecheck, bijv.
`.\scripts\build-matrix.ps1 -Toolchains msvc -Linkages shared`.

---

## 8. Het IBKR-voorbeeldprogramma (TestCppClient)

`vendor\tws-api\<versie>\samples\Cpp\TestCppClient\` is een interactief
demonstratieprogramma — geen testsuite. Het verstuurt o.a. demo-orders;
gebruik het **alleen met een paper account** en een draaiende TWS/Gateway.
Bouwen: configureer met `-DTWSAPI_BUILD_TESTCPPCLIENT=ON` (zie §6) of open
de `.sln` in Visual Studio. Starten:

```
TestCppClient.exe [host] [poort] [connectOptions]   # standaard 127.0.0.1:7496
```

---

## 9. Veelgemaakte fouten oplossen

| Symptoom | Oorzaak | Oplossing |
|---|---|---|
| `LNK2038: mismatch detected for 'RuntimeLibrary'` (MSVC) | CRT-mismatch (`/MT` vs `/MD`, of Debug/Release door elkaar) | Zet je project op dezelfde runtime als de library: **`/MD`** (of `/MDd` voor Debug). Nooit prefixes/toolchains mengen. |
| Runtime-crash bij API-aanroepen | Debug-exe met Release-library (of omgekeerd) | Overal dezelfde configuratie gebruiken. |
| “DLL niet gevonden” (`libtwsapi.dll`, `libprotobuf.dll`, `abseil_dll.dll`, `libstdc++-6.dll`, …) | `bin\` van de prefix niet op `PATH` / niet naast de exe | DLL’s uit de prefix (en, bij MinGW, uit de MinGW-`bin` van MSYS2-UCRT64) op `PATH` zetten of naast de exe kopiëren. Statisch linken vermijdt de twsapi/protobuf-DLL’s. |
| `0xC000007B` / “bad image” | 32-bits app tegen x64-library, of verkeerde configuratie | App als **x64** bouwen, in dezelfde configuratie als de library. |
| `LNK2019 … absl::lts_…` (statisch, MSVC) | Handmatig gelinkt zonder abseil-libraries, of een oude/ingekorte prefix gebruikt | `find_package(twsapi)` gebruiken met de volledige prefix (§3); handmatig: alle `absl_*.lib`/`utf8_range` uit `lib\` toevoegen. |
| `Could NOT find Protobuf (missing: Protobuf_PROTOC_EXECUTABLE)` | Alleen `lib\include` van een prefix overgenomen | Volledige prefix gebruiken incl. `share\`, `debug\` en `tools\` (§6, stap payload-kopie). |
| Verbinden lukt niet (`eConnect` → false) | TWS/Gateway draait niet, socket-API uit, verkeerde poort, ontbrekend Trusted IP, of clientId al in gebruik | Zie §5. |
| Linkfouten naar `__bid64_*` bij handmatig linken | `libbid` niet meegelinkt | Via CMake gaat dit automatisch (`bid`-target). Handmatig: `libbid.lib/.a` uit dezelfde prefix toevoegen. |
| MinGW-exe start niet (“libstdc++-6.dll not found”) | MinGW-runtime-DLL’s ontbreken | De `bin\` van je MSYS2-UCRT64-installatie (hier: `C:\msys64\ucrt64\bin`) op `PATH` zetten of de DLL’s naast de exe kopiëren; of statisch linken tegen de `mingw-static`-prefix. |
| `undefined symbol: __start_pb_defaults` (MinGW-linkfout) | LLVM-MinGW (`ld.lld`) kan protobufs sectiesymbolen niet maken | Gebruik GNU-MinGW (MSYS2 UCRT64, `ld.bfd`) als toolchain — zie §1. |
| Protobuf-versiefouten na het regenereren van `.proto` | `protoc`-versie ≠ gencode-versie in de drop | De meegeleverde `tools\protobuf\protoc.exe` (5.29.5) gebruiken, of `-DTWSAPI_GEN_PROTOBUF` met de bij de triplet passende protoc (§6/§7). |
| Preset-fout (“Invalid macro expansion…”) | Te oude CMake voor preset-versie 6 / `$env{}` in `toolchainFile` | Gebruik CMake ≥ 3.25 en de meegeleverde `vcpkg-chain.cmake` i.p.v. een `$env{}`-pad in presets (§6). |
| “No CMAKE_C_COMPILER could be found” in vcpkg’s detect_compiler (MinGW) | De MinGW-`bin` staat niet op `PATH` (vcpkg’s subproces erft alleen `PATH`) | Gebruik `build-matrix.ps1` (zet de UCRT64-`bin` zelf vooraan op `PATH`) of voeg `C:\msys64\ucrt64\bin` handmatig aan je `PATH` toe. |
| `undefined symbol: bid_fegetexceptflag` (GNU/MinGW/Linux) | Die twee BID-`fe*`-bronnen worden op GNU-platforms bewust uitgesloten (typedef-conflict met systeem-`<fenv.h>`, zie §7) | Gebruik de arithmetische BID-functies, of bouw met MSVC als je die twee symbolen echt nodig hebt. |
| `target "bid" … not found` bij `find_package(twsapi)` in een statisch project | Oude/ingekorte prefix zonder meegeleverde `bid`-package | Gebruik een volledige, actuele `dist\…`-prefix uit dit project (§3); verouderde prefixen van vóór de herstructurering worden niet ondersteund. |
| `CMakeCache.txt directory … is different than …` / *“source … does not match the source … used to generate cache”* bij configure | Projectmap verplaatst/hernoemd sinds de build-tree is aangemaakt (cache bevat het oude pad) | Verwijder per tree `CMakeCache.txt` + `CMakeFiles\` in `build\<preset>\` (of de hele tree) en configureer opnieuw; `vcpkg_installed\` mag blijven (§7, “Projectmap verplaatsen”). |
| Nieuwe versie gebouwd, maar `dist\…\<nieuwe-versie>\` ontbreekt/onvolledig of de verificatie leest een oude prefix | Pins niet gesynchroniseerd: preset-prefixes/root-standaard verwijzen nog naar de oude versie, terwijl de matrixscripts de laatste gesorteerde vendor-map gebruiken (§7 stap 4) | Werk root-`CMakeLists.txt`, `CMakePresets.json` en `vcpkg.json` bij (script: `-UpdatePins`), verwijder oude build-trees en bouw opnieuw. |

---

## 10. Licenties en versie-informatie

- **IBKR TWS API**: GPL-3.0 (zie `vendor\tws-api\<versie>\LICENSE` en de
  headers in de bronbestanden). Controleer wat dit betekent voor je eigen
  applicatie/distributie; dit is geen juridisch advies.
- **Protobuf / abseil**: BSD-3-Clause / Apache-2.0 (zie
  `vendor\tws-api\<versie>\THIRD_PARTY_LICENSES\`).
- **Intel BID-library**: Intel-licentie, zie
  `third_party\IntelRDFPMathLib\eula.txt`.
- Versies: TWS API **1050.02** (`vendor\tws-api\1050.02\API_VersionNum.txt`),
  Protobuf C++ **5.29.5**, C++-standaard **17**, platform **Windows/Linux x64**,
  configuratie **Release** (Debug: zie §6).
