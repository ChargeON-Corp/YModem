//
//  YModemType.swift
//  YModem
//
//  Created by ChargeON on 2026/4/7.
//


public enum YModemType {
    case soh
    case stx

    var value: UInt8 {
        switch self {
        case .soh: return 0x01
        case .stx: return 0x02
        }
    }
}
