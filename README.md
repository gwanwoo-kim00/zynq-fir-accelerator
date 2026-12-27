# Zynq 기반 FIR 필터 하드웨어 가속기

- 8탭 FIR 필터를 Verilog로 설계하고, Zynq-7020에서 AXI DMA로 ARM과 연결
- 같은 필터를 ARM(C 코드)과 FPGA 회로로 각각 실행해 정확도와 속도 비교
- 100만 샘플에서 오류 0, ARM 단일 코어 대비 5.76배

## 선택 이유와 목표

**선택 이유**

- 곱셈과 덧셈이 규칙적으로 반복되어 FPGA의 병렬 처리가 잘 드러나는 회로
- 파이프라인, 비트 폭, valid/ready, AXI, DMA를 한 프로젝트에서 다루기 위함
- 한 칩에 ARM과 FPGA가 있어 같은 조건에서 두 방식의 속도를 비교할 수 있음

**목표와 결과**

| 목표 | 결과 |
|---|---|
| 정답과 오차 0 | 시뮬레이션 1,000개, 보드 1,000,000개 모두 errors 0 |
| 100MHz 타이밍 만족 | 전체 시스템 WNS +2.973ns, 실패 0 |
| 파이프라인으로 타이밍 개선 | 필터 단독 74.2MHz → 211.7MHz |
| 1클럭에 결과 1개 | 보드 측정 샘플당 1.00클럭 (100만 개 10,058us) |
| 수신 측이 멈춰도 데이터 손실 없음 | 무작위 백프레셔 1,000개 손실 0 |
| 데이터 크기별 ARM 비교 | 100 ~ 1,000,000개 5단계 측정 |

- 언어: Verilog, C, Python, Tcl
- 역할: RTL 설계, 시뮬레이션·보드 실행, 결과 분석
- 툴: Vivado 2024.2, Vitis 2024.2
- 보드: Puzhi PZ7020-StarLite (xc7z020clg400-2)

## 구조

![block diagram](docs/block_diagram.png)

- 계수: ARM → AXI4-Lite → `coef_axi`
- 데이터: DDR → AXI DMA → AXI4-Stream → `fir8_last` → AXI DMA → DDR
- 초록색이 직접 설계한 모듈 (`fir_top` 안에 포함), DMA와 인터커넥트는 Xilinx IP

Vivado Block Design

![block design](docs/block_design.png)

| 모듈 | 역할 |
|---|---|
| `fir_top` | 최상위. AXI 포트, 리셋 극성 변환, 출력 스케일 |
| `fir8_last` | 8탭 필터. 4단 파이프라인, valid/ready, TLAST |
| `coef_axi` | AXI4-Lite 슬레이브 (쓰기·읽기 5개 채널) |
| `coef_regs` | 계수 레지스터 8개 |

| 주소 | 대상 |
|---|---|
| 0x4000_0000 ~ 0x4000_001C | 계수 c0 ~ c7 (4바이트 간격) |
| 0x4040_0000 | AXI DMA 제어 레지스터 |

## 동작 원리

**필터 계산**

```
y[n] = c0·x[n] + c1·x[n-1] + ... + c7·x[n-7]
```

- 계수: 287, 1571, 5375, 9151, 9151, 5375, 1571, 287 (저역통과, 샘플링 1000Hz·차단 100Hz 기준)
- 소수 계수에 32768(2^15)을 곱해 정수로 사용, 출력에서 `y >>> 15`로 복원
- 비트 폭: 입력·계수 16 → 곱셈 32 → 4개 합 34 → 8개 합 35

![noise example](docs/noise_example.png)

- 같은 계수로 PC에서 계산한 예. 10Hz 신호는 통과, 300Hz 잡음은 약 3%로 감소

**파이프라인**

![pipeline](docs/pipeline.png)

- 지연 4클럭, 처리량 1샘플/클럭
- valid와 last도 데이터와 같은 단수로 지연

**valid / ready**

```verilog
wire en = out_ready || !out_valid;
assign in_ready = en;
```

- 수신 측이 받을 수 있거나 출력 레지스터가 비어 있을 때만 진행
- 그 외에는 파이프라인 전체 정지

**AXI4-Lite**

```verilog
wire wr_en = awvalid && wvalid && !bvalid;
wire rd_en = arvalid && !rvalid;
```

- 주소와 데이터가 모두 도착했을 때 한 번에 수신 → 따로 보관하는 레지스터 불필요
- 응답(bvalid, rvalid)은 상대가 받을 때까지 유지

## 검증

| 대상 | 내용 | 결과 |
|---|---|---|
| `fir8_ready` | 무작위 백프레셔 | 1000 / 1000 |
| `fir8_last` | 결과와 TLAST 위치 | 1000 / 1000 |
| `coef_axi` | 무작위 간격 쓰기·읽기 | 각 200회 PASS |
| `fir_top` | 계수 쓰기 → 1,000개, 양쪽 무작위 정지, 250개마다 TLAST | 1000 / 1000 |
| 보드 | ARM 계산과 비교 | 1,000,000개 errors 0 |

```
PASS: 1000 / 1000 (first = -287, last = 5441)
```

계수 쓰기 (AXI4-Lite)

![coef write](docs/wave_coef_write.png)

- 빨간 박스: 주소 0, 4, ..., 28에 계수 287, 1571, 5375, 9151, 9151, 5375, 1571, 287을 순서대로 쓰기

첫 결과와 백프레셔

![backpressure](docs/wave_backpressure.png)

- 빨간 박스: 375ns에 받은 첫 입력의 결과 -287이 4번째 클럭 엣지(405ns)에서 출력
- 노란 박스: out_ready가 0인 동안(485 ~ 525ns) in_ready도 0이 되고, out_data는 -30910을 유지

- 첫 값 확인: -32768 × 287 ÷ 32768 = -287
- 일부러 틀린 회로(`!bvalid` 누락 등)를 넣어 테스트벤치가 검출하는지 확인

## 타이밍, 자원

**파이프라인 전후 (필터 단독, 구현 기준, 100MHz)**

| | WNS | 실패 경로 | 최대 클럭 | LUT | FF | DSP |
|---|---|---|---|---|---|---|
| `fir8` (파이프라인 전) | -3.486ns | 48 | 74.2MHz | 2 | 98 | 8 |
| `fir8_pipe` (파이프라인 후) | +5.277ns | 0 | 211.7MHz | 35 | 135 | 8 |
| `fir8_last` (최종, valid/ready·TLAST 추가) | +5.044ns | 0 | 201.8MHz | 39 | 138 | 8 |

- 원인: 곱셈 결과 8개를 한 클럭에 모두 더해 덧셈 경로가 길어짐
- 해결: 곱셈 뒤와 덧셈 중간에 레지스터를 넣어 분리 → 최대 클럭 약 2.9배
- FF 37개와 LUT 33개 추가, DSP 수는 그대로
- 최대 클럭은 WNS로 계산한 값: 1000 / (10 - WNS)
- 모든 타이밍은 -2 속도 등급(xc7z020clg400-2) 설정 기준

**전체 시스템 (DMA, 인터커넥트 포함, 구현 기준, 100MHz)**

![timing](docs/timing_system_impl.png)

| 자원 | 사용 | 비율 |
|---|---|---|
| LUT | 4,159 | 7.8% |
| FF | 5,983 | 5.6% |
| BRAM | 2 | 1.4% |
| DSP | 8 | 3.6% |

## 보드 측정 결과

![board](docs/board_photo.jpg)

비교 조건: ARM Cortex-A9 666MHz 코어 1개, C 코드 -O2, NEON 미사용 / FPGA 100MHz. FPGA 시간은 캐시 정리와 DMA 설정 포함

| 샘플 수 | ARM | FPGA (캐시 줄 단위) | FPGA (캐시 전체) |
|---|---|---|---|
| 100 | 6us | 9us (0.74x) | 655us (0.01x) |
| 1,000 | 62us | 33us (1.86x) | 407us (0.15x) |
| 10,000 | 616us | 299us (2.05x) | 518us (1.18x) |
| 100,000 | 6,162us | 2,868us (2.14x) | 1,557us (3.95x) |
| 1,000,000 | 61,623us | 28,129us (2.19x) | 10,682us (5.76x) |

다시 실행한 결과 (1,000,000개 5.77x, 위 표와 거의 같음)

![run](docs/run_result.png)

- `line by line`: 캐시 줄 단위, `whole cache`: 캐시 전체
- `filter`: DMA + 필터 시간, `cache`: 캐시 정리 시간

### 병목 분석과 개선

- 첫 측정: 100만 개에 28,382us. 1클럭에 1개면 10,000us여야 하므로 약 18,000us가 필터 밖에서 소요
- 구간을 나눠 측정: 필터 10,057us(36%), 캐시 정리 18,266us(64%)
- 원인: 4MB 버퍼를 32바이트 줄 단위로 약 37만 번 처리. L2 캐시는 512KB(약 1만 6천 줄)
- 개선: 데이터가 클 때 캐시 전체를 한 번에 flush

| 1,000,000개 | 개선 전 | 개선 후 |
|---|---|---|
| 필터 + DMA | 10,057us | 10,058us |
| 캐시 정리 | 18,071us | 624us |
| 합계 | 28,129us | 10,682us |
| ARM 대비 | 2.19x | 5.76x |

- 전체 flush는 크기와 무관하게 약 400 ~ 650us → 1만 개 이하는 줄 단위가 유리
- 100개에서는 DMA·캐시 처리 시간 때문에 ARM이 더 빠름

## 트러블슈팅

### 1. 결과가 0일 때 데이터 손실

- 현상: 1,000개 중 990개만 일치
- 원인: 진행 조건을 `out_ready || !y`로 작성. 결과값 0을 "비어 있음"으로 판단
- 해결: `out_ready || !out_valid`
- 처음 테스트에는 결과가 0인 구간이 없어 검출되지 않음 → 입력에 0 구간 추가

### 2. 시뮬레이션은 통과했지만 다중 드라이버

- 현상: 시뮬레이션 PASS, 합성 검사에서 multiple driver 검출
- 원인: last 파이프라인의 리셋에서 `out_last` 대신 `out_valid`를 초기화해 두 always 블록이 같은 레지스터를 구동
- 해결: `out_last <= 0`으로 수정

### 3. 가짜 PASS

- 현상: Vivado에서 PASS가 출력됐지만 비교가 이루어지지 않음
- 원인: 정답 파일(.mem)을 찾지 못해 양쪽 모두 X. `X === X`는 참
- 해결: 출력에 X가 있으면 실패 처리, 파일 없이 정답을 계산하는 `tb_fir_top_calc.v`로 재검증

## 실행 방법

시뮬레이션 (Icarus Verilog)

```
iverilog -g2012 -o sim tb/tb_fir_top_calc.v rtl/fir_top.v rtl/fir8_last.v rtl/coef_axi.v rtl/coef_regs.v
vvp sim
```

보드

1. Vivado 프로젝트(xc7z020clg400-2)에 `rtl/*.v` 추가, Block Design 생성 후 ZYNQ7 Processing System 추가
2. Tools > Run Tcl Script로 `scripts/ps_setup.tcl`, `scripts/bd_connect.tcl` 순서로 실행
3. HDL Wrapper 생성 → Bitstream 생성 → Export Hardware (Include bitstream)
4. `sw/build_vitis.py`의 경로(`XSA_DEFAULT`, `WORK_ROOT`) 수정 후 `sw/1_build.bat` 실행
5. 보드 연결(JTAG, UART) 후 `sw/2_run.bat` 실행 → `result.txt`

## 파일 구성

```
rtl/        fir_top, fir8_last, coef_axi, coef_regs
rtl/steps/  중간 단계 (fir8 → fir8_pipe → fir8_ready)
tb/         테스트벤치, 시험 벡터
python/     계수·입력·정답 생성
scripts/    PS 설정, Block Design 연결, 필터 타이밍 비교, 파형 표시
sw/         ARM C 코드, 빌드·실행 스크립트
results/    보드 실행·타이밍 결과 원문
docs/
```

## 고찰

- 이론값을 먼저 계산해 두어야 병목을 알아챌 수 있음. 2.17배라는 결과만 봤다면 캐시 문제를 지나쳤을 것
- 가속기의 속도는 계산 회로만으로 정해지지 않음. 데이터를 옮기고 맞추는 시간까지 봐야 함
- 시뮬레이션 PASS만으로는 부족함. 합성 검사, 실제 출력값 확인이 함께 필요

## 한계

- 8탭 고정 (계수만 실행 중 변경 가능)
- 출력은 반올림이 아닌 내림
- 묶음이 끝나도 이전 입력이 필터에 남음 → 마지막 8개 입력을 0으로 채워 초기화
- AXI4-Lite WSTRB 미지원 (32비트 단위 쓰기만 가능)
- ARM은 NEON을 쓰지 않은 값. 사용하면 차이가 줄어들 수 있음
