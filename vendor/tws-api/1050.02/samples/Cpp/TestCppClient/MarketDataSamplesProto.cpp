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

#include "StdAfx.h"

#include "MarketDataSamplesProto.h"

#if !defined(USE_WIN_DLL)

protobuf::MarketDataRequest MarketDataSamplesProto::OddLotBidAskQuotesRequest(int reqId, const protobuf::Contract& contract){
    //! [odd_lot_bid_ask_quotes_request]
    protobuf::MarketDataRequest marketDataRequestProto;
    marketDataRequestProto.set_reqid(reqId);
    *marketDataRequestProto.mutable_contract() = contract;
    marketDataRequestProto.set_genericticklist("787");
    //! [odd_lot_bid_ask_quotes_request]
    return marketDataRequestProto;
}

protobuf::MarketDataRequest MarketDataSamplesProto::RegulatorySnapshotRequest(int reqId, const protobuf::Contract& contract){
    //! [regulatory_snapshot_request]
    protobuf::MarketDataRequest marketDataRequestProto;
    marketDataRequestProto.set_reqid(reqId);
    *marketDataRequestProto.mutable_contract() = contract;
    marketDataRequestProto.set_regulatorysnapshot(true);
    //! [regulatory_snapshot_request]
    return marketDataRequestProto;
}

protobuf::CancelMarketData MarketDataSamplesProto::CancelMarketDataRequest(int reqId){
    //! [cancel_market_data_request]
    protobuf::CancelMarketData cancelMarketDataProto;
    cancelMarketDataProto.set_reqid(reqId);
    //! [cancel_market_data_request]
    return cancelMarketDataProto;
}

#endif
