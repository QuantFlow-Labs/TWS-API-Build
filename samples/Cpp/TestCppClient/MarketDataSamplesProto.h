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
#ifndef TWS_API_SAMPLES_TESTCPPCLIENT_MARKETDATASAMPLESPROTO_H
#define TWS_API_SAMPLES_TESTCPPCLIENT_MARKETDATASAMPLESPROTO_H

#include "MarketDataRequest.pb.h"
#include "CancelMarketData.pb.h"
#include "Contract.pb.h"

class MarketDataSamplesProto {
public:
#if !defined(USE_WIN_DLL)
    static protobuf::MarketDataRequest OddLotBidAskQuotesRequest(int reqId, const protobuf::Contract& contract);
    static protobuf::MarketDataRequest RegulatorySnapshotRequest(int reqId, const protobuf::Contract& contract);
    static protobuf::CancelMarketData CancelMarketDataRequest(int reqId);
#endif
};

#endif
