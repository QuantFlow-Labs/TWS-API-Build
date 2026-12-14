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

#include "ContractSamplesProto.h"

#if !defined(USE_WIN_DLL)
protobuf::Contract ContractSamplesProto::IBMStockAtSmart(){
    //! [IBM_stock_at_smart]
    protobuf::Contract contractProto;
    contractProto.set_symbol("IBM");
    contractProto.set_sectype("STK");
    contractProto.set_exchange("SMART");
    contractProto.set_currency("USD");
    //! [IBM_stock_at_smart]
    return contractProto;
}

protobuf::Contract ContractSamplesProto::MSFTStockAtSmart() {
    //! [MSFT_stock_at_smart]
    protobuf::Contract contractProto;
    contractProto.set_symbol("MSFT");
    contractProto.set_sectype("STK");
    contractProto.set_exchange("SMART");
    contractProto.set_currency("USD");
    //! [MSFT_stock_at_smart]
    return contractProto;
}
#endif
