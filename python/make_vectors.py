"""FIR 시험용 입력, 계수, 정답 파일을 만든다. (numpy, scipy 필요)

실행: python make_vectors.py [저장할 폴더]
"""
import sys
from pathlib import Path

import numpy as np
from scipy.signal import firwin

TAPS = 8
N = 1000

out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(".")

# 샘플링 1000Hz, 100Hz까지 통과시키는 저역통과 필터. 소수에 32768을 곱해 16비트 정수로 바꾼다.
coef = np.round(firwin(TAPS, 100, fs=1000) * 32768).astype(np.int64)

rng = np.random.default_rng(1)
x = rng.integers(-32768, 32768, N, dtype=np.int64)
x[:20] = -32768      # 가장 작은 값이 이어지는 경우
x[20:40] = 32767     # 가장 큰 값이 이어지는 경우
x[40:100] = 0        # 결과가 0인 경우 (0도 유효한 결과)

# y[n] = c0*x[n] + c1*x[n-1] + ... + c7*x[n-7]
y = np.convolve(x, coef)[:N]


def save(name, values, bits):
    digits = (bits + 3) // 4
    lines = [f"{int(v) & ((1 << bits) - 1):0{digits}x}" for v in values]
    (out / name).write_text("\n".join(lines) + "\n")


save("coef.mem", coef, 16)
save("input.mem", x, 16)
save("expected.mem", y, 35)
print("계수:", coef.tolist(), " 합:", int(coef.sum()))
