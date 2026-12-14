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

#include "Decimal.h"
#include "OrderSamplesProto.h"

#if !defined(USE_WIN_DLL)
protobuf::PlaceOrderRequest OrderSamplesProto::CreatePlaceOrderRequest(int orderId, protobuf::Contract contractProto, protobuf::Order orderProto) {
    // ! [place_order_request]
    protobuf::PlaceOrderRequest placeOrderRequestProto;
    placeOrderRequestProto.set_orderid(orderId);
    placeOrderRequestProto.mutable_contract()->CopyFrom(contractProto);
    placeOrderRequestProto.mutable_order()->CopyFrom(orderProto);
    // ! [place_order_request]
    return placeOrderRequestProto;
}

protobuf::Order OrderSamplesProto::LimitOrder(std::string action, Decimal quantity, double limitPrice, bool transmit) {
    //! [limit_order]
    protobuf::Order orderProto;
    orderProto.set_action(action);
    orderProto.set_ordertype("LMT");
    orderProto.set_totalquantity(DecimalFunctions::decimalStringToDisplay(quantity));
    orderProto.set_lmtprice(limitPrice);
    orderProto.set_tif("DAY");
    orderProto.set_transmit(transmit);
    //! [limit_order]
    return orderProto;
}

protobuf::Order OrderSamplesProto::BetaHedgeOrder(int parentId, std::string action, std::string hedgeParam, int hedgeMaxSize, bool transmit) {
    //! [beta_hedge_order]
    protobuf::Order orderProto;
    orderProto.set_parentid(parentId);
    orderProto.set_action(action);
    orderProto.set_ordertype("MKT");
    orderProto.set_tif("DAY");
    orderProto.set_hedgetype("B");
    orderProto.set_hedgeparam(hedgeParam);
    orderProto.set_hedgemaxsize(hedgeMaxSize);
    orderProto.set_transmit(transmit);
    //! [beta_hedge_order]
    return orderProto;
}
#endif
