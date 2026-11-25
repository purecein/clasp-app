//
//  ResponseMatch.swift
//  ClaspDevice
//

// 6x4F 응답 대응 조건(순수). 입력 프레임은 reportID 제외 63바이트(FrameIndex 기준).
// 응답이 다음 요청 뒤에 올 수 있으므로(사전 확인 2-5) 섹션·Key ID로 대응시킨다.

public enum ResponseMatch {
    /// 읽기 응답: 길이 63, [0]=0x12, [3]=0x3c, [5]=섹션, [6]=Key ID. 체크섬은 여기서 보지 않는다
    /// (불일치 응답도 요청과 대응시킨 뒤 parseConfigResponse가 오류로 처리하고 원본을 로그에 남긴다).
    public static func configResponse(section: FrameSection, keyID: UInt8) -> FrameMatch {
        FrameMatch("읽기 응답 섹션 0x\(String(section.rawValue, radix: 16)) KeyID \(keyID)") { frame in
            frame.count == FrameConstant.length
                && frame[FrameIndex.header] == FrameConstant.header
                && frame[FrameIndex.kind] == FrameConstant.responseKind
                && frame[FrameIndex.section] == section.rawValue
                && frame[FrameIndex.keyID] == keyID
        }
    }

    /// 쓰기 에코: 보낸 프레임과 바이트가 같은 입력(사전 확인 2-5).
    public static func echo(of sent: [UInt8]) -> FrameMatch {
        FrameMatch("에코") { FrameCodec.isEcho(sent: sent, received: $0) }
    }

    /// 제품명 응답: [0]=0x12이고 UTF-16LE 제품명이 들어 있는 프레임(F11). [3] 값과 응답 안 배치는 문서에 기록이 없어 가정하지 않는다.
    public static func productName(_ name: String) -> FrameMatch {
        FrameMatch("제품명 응답 \(name)") { frame in
            frame.count == FrameConstant.length
                && frame[FrameIndex.header] == FrameConstant.header
                && FrameCodec.containsProductName(frame, name: name)
        }
    }
}
