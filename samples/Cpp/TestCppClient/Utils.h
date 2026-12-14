/*
 * C++ TestCppClient
 *
 * Copyright (C) 2013-2026  Interactive Brokers LLC
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <https://www.gnu.org/licenses/>.
 */

#pragma once
#ifndef TWS_API_SAMPLES_TESTCPPCLIENT_UTILS_H
#define TWS_API_SAMPLES_TESTCPPCLIENT_UTILS_H

#include <vector>
#include <cstdint>
#include <string>
#include "CommonDefs.h"

class Utils {

public:
    static inline bool is_base64(std::uint8_t c);
    static std::vector<std::uint8_t> base64_decode(std::string const&);

    static std::string doubleMaxString(double d, std::string def);
    static std::string doubleMaxString(double d);
    static std::string intMaxString(int value);
    static std::string llongMaxString(long long value);

    static std::string getFundDistributionPolicyIndicatorName(FundDistributionPolicyIndicator fundDistributionPolicyIndicator);
    static std::string getFundAssetTypeName(FundAssetType fundAssetType);
    static std::string getOptionExerciseTypeName(OptionExerciseType optionExerciseType);

private:
    static std::string longMaxString(long value);
};

#endif
