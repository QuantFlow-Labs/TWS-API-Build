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
#ifndef TWS_API_SAMPLES_TESTCPPCLIENT_CONTRACTSAMPLES_H
#define TWS_API_SAMPLES_TESTCPPCLIENT_CONTRACTSAMPLES_H

struct Contract;

class ContractSamples {
public:
	static Contract IBMBond();
	static Contract IBKRStk();
	static Contract HKStk();
	static Contract EurGbpFx();
	static Contract Index();
	static Contract CFD();
	static Contract USStockCFD();
	static Contract EuropeanStockCFD();
	static Contract CashCFD();
	static Contract EuropeanStock();
	static Contract OptionAtIse();
	static Contract USStock();
	static Contract etf();
	static Contract USStockAtSmart();
	static Contract IBMUSStockAtSmart();
	static Contract USStockWithPrimaryExch();
	static Contract BondWithCusip();
	static Contract Bond();
	static Contract MutualFund();
	static Contract Commodity();
	static Contract USOptionContract();
	static Contract OptionAtBox();
	static Contract OptionWithTradingClass();
	static Contract OptionWithLocalSymbol();
	static Contract DutchWarrant();
	static Contract SimpleFuture();
	static Contract FutureWithLocalSymbol();
	static Contract FutureWithMultiplier();
	static Contract WrongContract();
	static Contract FuturesOnOptions();
	static Contract ByISIN();
	static Contract ByConId();
	static Contract OptionForQuery();
	static Contract StockComboContract();
	static Contract FutureComboContract();
	static Contract SmartFutureComboContract();
	static Contract OptionComboContract();
	static Contract InterCmdtyFuturesContract();
	static Contract NewsFeedForQuery();
	static Contract BTbroadtapeNewsFeed();
	static Contract BZbroadtapeNewsFeed();
	static Contract FLYbroadtapeNewsFeed();
	//static Contract MTbroadtapeNewsFeed();
	static Contract ContFut();
	static Contract ContAndExpiringFut();
	static Contract Warrants();
	static Contract IBKRATSContract();
	static Contract CryptoContract();
	static Contract StockWithIPOPrice();
	static Contract ByFIGI();
	static Contract ByIssuerId();
	static Contract Fund();
	static Contract OptForecastx();
	static Contract OptForecastxZeroStrike();
	static Contract OptForecastxByConId();
};

#endif
