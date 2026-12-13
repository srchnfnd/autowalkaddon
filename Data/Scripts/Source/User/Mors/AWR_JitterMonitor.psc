Scriptname Mors:AWR_JitterMonitor extends Quest

actor property PlayerRef auto const mandatory
Mors:AutoWalk property AutoWalkScript auto const mandatory
idle property IdleStop auto const mandatory

; Footstep capability check results - persisted via ModLocalData by main script
bool bWalkFootstepSupported = false
bool bFastWalkFootstepSupported = false
bool bJogFootstepSupported = false
bool bRunFootstepSupported = false
bool bWalkFootstepChecked = false
bool bFastWalkFootstepChecked = false
bool bJogFootstepChecked = false
bool bRunFootstepChecked = false

bool property bUseAnimationFootstepCheck = true auto hidden; MCM option

Rochet2:EffortlessMovementControlQuestScript  EffortlessMovementControl = None

InputEnableLayer AutoWalkInputLayer = None
; 걷는 동안 VATS/전투(무기 꺼내기) 입력을 막는 레이어. AutoWalkInputLayer는 WalkSpeed 복원 시점(TIMER_RESTORE_WALK_SPEED)에
; 삭제되므로 걷기 전체 기간 동안 유지되는 별도 레이어를 쓴다. PrepareForWalking()에서 만들고 CleanupAfterWalking()에서 지운다.
; True Third Person(nexus 109159) 사용 시 걷는 도중 VATS 키로 무기가 drawn 상태가 되면 path finder가 혼란을 일으킨다.
InputEnableLayer AutoWalkCombatInputLayer = None
; 걷는 도중 무기가 drawn 상태가 됐을 때 강제 sheathe를 재시도하는 간격 (sheathe가 실패해도 매 틱 반복하지 않도록)
float fLastWeaponSheatheTime = 0.0
float fWeaponSheatheRetryInterval = 3.0 const

int WalkSpeedSave = 0
int TIMER_RESTORE_WALK_SPEED = 50 const
int TIMER_RESTORE_3RD_PERSON = 60 const
int TIMER_MONITOR_JITTER = 40 const
int TIMER_OVER_ENCUMBRANCE_CHECK = 70 const
bool bWalkSpeedRestoreScheduled = false
bool bIsPreparedForWalking = false
bool bWasUsingEffortlessMovementControl = false
float fSpeedMultSave = 100.0
float fSpeedMultBaseSave = 100.0
bool bHasNotifiedSpeedHandicap = false
float PENALTY_NOTIFY_THRESHOLD = 15.0 const
ActorValue SpeedMultAV = None ; Fallout4.esm|0x000002DA (SpeedMult)

Spell Property SpeedMultBuffSpell Auto
ActorValue Property CarryWeight auto
ActorValue Property RightMobilityCondition auto const
ActorValue Property LeftMobilityCondition auto const

bool bSpeedMultNormalizedBySpell = false
float fSpeedMultNormalizeDamage = 0.0

; 아래 두 변수는 더 이상 쓰지 않는다(세이브 호환을 위해 선언만 남김). const가 아니라서 세이브에 저장된 예전 값이
; 소스의 초기값을 덮어썼고, 그 때문에 재시도 카운트가 매번 0으로 돌아가 "포기" 안전망이 작동하지 않았다.
; (2026-12-06 로그 03:42:37~03:43:45: 약 15초 간격의 리셋 5회가 모두 TryCount=1)
; 대신 iMaxJitterResetRetry / fResetRetryProgressDistance를 쓴다.
int  MaxResetPathingTryCount = 3
float MinResetPathingInterval = 20.0
; 같은 자리에서 ResetPathing을 이 횟수만큼 해도 풀리지 않으면 다음 감지 때 걷기를 포기한다(NavigationFailure).
int iMaxJitterResetRetry = 3 const
; 마지막 지터 리셋 위치에서 이 거리(유닛) 넘게 벗어났으면 그 리셋은 성공한 것으로 보고 카운트를 0으로 되돌린다.
; 시간 간격으로 따지면 제자리 정지 판정(약 14초)과 리셋 주기가 맞물려 카운트가 쌓이지 않거나,
; 반대로 험한 길에서 서로 다른 곳의 지터가 합산될 수 있어 위치로 따진다. 달리기 속도는 초당 약 370.
float fResetRetryProgressDistance = 500.0 const
float fLastJitterResetX = 0.0
float fLastJitterResetY = 0.0
float  LastResetPathingTime = 0.0
int  ResetPathingTryCount = 0

; SUP F4SE 플러그인(SUP_F4SE.dll)의 ActorIsSwimming()을 사용한다.
; 플러그인이 없으면 false를 반환하므로 순정 상태에서도 안전하게 실패한다.
bool bLastSampleSwimming = false

; 과적(overencumbered) 대응.
; 걷기 도중 과적 상태가 바뀌면 WalkSpeed를 제어하고, 과적 중에는 발자국 rate 판정을 건너뛴다.
; GetInventoryWeight()는 인벤토리 전체를 순회하므로 매 틱 호출하지 않는다. 검출은 두 갈래로 한다:
;  1) OnItemAdded/OnItemRemoved 이벤트 -> 즉시 재계산 (가장 흔한 아이템 기반 과적)
;  2) fEncumbranceCheckInterval마다 폴링     -> 다른 모드 디버프로 CarryWeight 임계값만 바뀌는
;     경우의 안전망. 이벤트로는 감지 불가능한 이 시나리오를 EMC는 놓치는데, 여기선 못 잡게 두지 않는다.
float fEncumbranceCheckInterval = 10.0 const
float LastEncumbranceCheckTime = -1.0
bool bOverEncumbered = false	; 마지막 계산 시점의 과적 상태 (ExecuteSample에서 사용)
bool bLastOverEncumbered = false	; 전이 감지용 이전 상태
bool bHasNotifiedEncumbrance = false

CustomEvent MonitoringStopped

struct MonitorData
	float distance
	float speed
	float yawDelta
	float animSpeed
	int footstepsLeft
	int footstepsRight
	int limpCount
	bool runModeMismatch
	float sampleTime
endStruct

struct MonitorResult
	int resultCode		; 0: continue, 1: jitter detected, 2: restart monitoring (WalkSpeed changed), 3: footstep checks complete, restore WalkSpeed
	int newWalkSpeed	; valid when resultCode == 2
endStruct

float fFootstepCheckDuration = 2.0 const
; 아래 관측값은 Mors/jitter_log 분석 결과 (2026-10). 이동평균 창(12샘플) 기준 한쪽 발 초당 발자국 수.
; 걷기/빠른걷기/조깅은 좁은 길에서 감속하면 정상 주행 중에도 0.3~0.6까지 떨어지므로 기존 값을 유지한다.
float fExpectedWalkFootstepRate = 0.21 const	; 초당 걷기 발자국 수 (관측: 정상 0.73~0.96, 출발 직후 0.29까지, IsRunning=False)
float fExpectedFastWalkFootstepRate = 0.36 const ; 초당 빠른 걷기 발자국 수 (관측: 정상 0.95~1.30, 감속 시 0.42까지, IsRunning=False)
float fExpectedJogFootstepRate = 0.48 const ; 초당 Jogging 발자국 수 (관측: 정상 1.41~1.82, 감속 시 0.56까지, IsRunning=False)
float fExpectedRunFootstepRate = 0.75 const	; 초당 뛰기 발자국 수 (관측: 정상 0.96~1.71, 걷기-뛰기 반복/회전 댄스 0.5~1.2, IsRunning=True)

; 정상 주행 시 초당 이동 거리 (관측: 걷기 80~100, 빠른걷기 110~128, 조깅 230~290, 달리기 330~375)
float fExpectedWalkDistancePerSec = 85.0 const
float fExpectedFastWalkDistancePerSec = 115.0 const
float fExpectedJogDistancePerSec = 255.0 const
float fExpectedRunDistancePerSec = 360.0 const

float fJitterSpeedThreshold = 15.0 const ; TODO: 관측값 확보(걷기 75, 뛰기 320)
; 제자리 회전 댄스 판정용 초당 회전각. (관측: 정상 주행 최대 73°/s(출발 직후 정렬), 회전 댄스 94~205°/s)
float fJitterYawThreshold = 90.0 const
float fSpinMaxDistanceRatio = 0.4 const ; 회전 댄스: 초당 이동 거리가 기대값의 이 비율 미만일 때만 판정
float fJitterDistanceThreshold = 10.0 const ; 애니속도 0일 때 제자리에 멈춰 있다고 판단하는 초당 이동 거리

; 걷기-뛰기 반복(Run 모드에서 IsRunning이 계속 False) 판정.
; 관측: 정상 달리기는 회전 중에도 AvgRunModeMismatch<=0.92이면서 이동 거리 >=212/s,
;       걷기-뛰기 반복/절뚝임은 AvgRunModeMismatch 0.75~1.0이면서 이동 거리 60~130/s.
float fRunModeMismatchThreshold = 0.75 const
float fRunModeMismatchMaxDistanceRatio = 0.5 const ; 기대 달리기 이동 거리의 이 비율 미만일 때만 판정 (360 * 0.5 = 180)

; 단일 샘플 즉시 판정 (이동평균 창이 찰 때까지 기다리지 않는다).
; 관측: 정상 보행은 샘플(약 0.65초)당 발자국 0~2개, 비교대(같은 발 연속) 0~1회.
;       회전 댄스/진동은 샘플당 발자국 5~19개, 같은 발 연속 3~19회.
float fFootstepBurstRatePerSec = 6.0 const ; 초당 발자국(좌+우) 이 이상이면 발자국 폭주 (정상 최대 약 3.4)
int iFootstepBurstMinCount = 4 const
int iLimpBurstCount = 3 const ; 한 샘플 안의 같은 발 연속 횟수

; 이동평균 창이 다 차기 전(출발 직후, ResetPathing 직후) 조기 판정.
int iEarlyCheckMinSamples = 5 const
float fEarlyLimpThreshold = 0.5 const ; 조기 판정용 AvgLimpCount 임계값 (정상 출발 시 0~0.08)

float fMonitorInterval = 0.4 const
; 샘플 간격이 이 값을 넘으면 타이머가 밀린 것(메뉴/지도로 게임이 멈춤, 로딩 등)으로 보고 그 샘플을 버린다.
; 예전 기준은 fMonitorInterval * 3 = 1.2초였다. 그런데 실제 샘플 간격은 타이머 0.4초에 틱마다의 네이티브 호출
; 시간이 더해져 0.8초 안팎이고, 세션에 따라 1.0초까지 늘어난다. 그러면 정상 샘플도 1.2~1.4초로 잡혀
; 3~4개 중 하나가 버려지고(2026-12-06 16시대 로그: 평균 1.01초, 654개 중 150개 폐기), 12개 창이 차는 데
; 12~14초가 걸려 감지가 늦어졌다. 판정은 모두 초당 비율로 하므로 샘플이 조금 길어도 문제없다.
float fMaxSampleDeltaTime = 2.5 const
; 한 샘플의 같은 발 연속(Limp burst)은 횟수와 함께 초당 횟수도 본다. 샘플이 길면 횟수가 저절로 늘기 때문이다.
float fLimpBurstRatePerSec = 3.0 const
; 미끄러짐 조기 판정: 걷는 동작 없이 미끄러지듯 이동하는 상태. 이동은 하는데 발자국 이벤트가 전혀 없다.
; (2026-12-06 로그 03:27:44, 04:46:23: 출발 직후 anim=58.6 고정, 발자국 0, 초당 약 60으로 12~17초 이동)
; 이동평균 창(12샘플)이 찰 때까지 기다리면 10~17초가 걸리므로, 이동 중 발자국 0인 샘플이 이 횟수만큼
; 연속되면 바로 판정한다. 정상 걷기는 가장 느린 속도에서도 샘플당 발자국이 1개 이상 나온다.
int iSlideSampleLimit = 5 const
float fSlideMinSpeed = 30.0 const ; 초당 이동 거리가 이 값을 넘어야 "이동 중"으로 본다 (가장 느린 걷기 약 62)
int iSlideSampleCount = 0
; [실험 2026-12-06] 1인칭 강제 전환 뒤 3인칭 복귀 시점. 예전에는 고정 시간(출발 2초, 지터 복구 3초) 뒤에 복귀했다.
; 가구가 모인 곳의 로그(06:19:55, 06:22:59)에서, 아직 몸을 돌리며 방향을 잡는 중(샘플당 20 이동)에 3인칭으로
; 돌아가면 직후에 다시 멈춰 서서 14초를 더 기다렸다. 복귀 시점에 이미 달리고 있던 경우(06:20:14, 06:23:29)는
; 그대로 달렸다. 그래서 기대 속도의 fRestore3rdSpeedRatio 이상으로 움직이는 샘플이 iRestore3rdGoodSamples개
; 연속 나온 뒤에 복귀하고, 그렇지 않아도 움직인 시간이 fRestore3rdMaxWait초를 넘으면 복귀한다.
bool bRestore3rdPending = false
int iRestore3rdGoodCount = 0
int iRestore3rdGoodSamples = 2 const
float fRestore3rdSpeedRatio = 0.5 const
float fRestore3rdMaxWait = 8.0 const
; fRestore3rdMaxWait는 "서 있지 않은 시간"만 센다. 출발 직후에는 목적지 계산과 경로 탐색으로 8초 넘게 서 있는 일이
; 흔한데(로그 06:34:23, 06:36:44), 그 시간까지 세면 막 몸을 돌리기 시작한 순간에 3인칭으로 돌아가게 된다.
; 모니터가 돌지 않는 등의 경우를 위한 절대 상한은 fRestore3rdHardLimit초(타이머).
float fRestore3rdActiveTime = 0.0
float fRestore3rdHardLimit = 30.0 const
; ----- Load Door(Teleport Door) 앞에서 미리 1인칭으로 전환 -----
; 3인칭에서는 AI 구동 중인 플레이어가 Load Door를 열어도 Teleport가 일어나지 않는다(1인칭에서는 된다).
; 예전에는 문 앞에 서 버린 것을 지터 감지가 잡아 1인칭 전환 + ResetPathing을 해 주기를 기다렸다(최소 4.8초, 엇박자 가능).
; 이제는 주변의 Load Door 위치를 미리 모아 두고, 문으로 다가가는 것이 보이면 문을 열기 전에 1인칭으로 바꾼다.
; 문에서 멀어지면 기존 3인칭 복귀 로직(_Request3rdPersonRestore)이 되돌린다.
; 2026-12-13 로그: FindAllReferencesWithFormType()은 거리 인자와 무관하게 다른 셀/월드스페이스의 문까지
; 440~518개를 돌려준다(실내에서도 518개). 그래서 플레이어와 같은 공간에 있고 반경 안인 것만 직접 걸러 담는다.
; 같은 날 두 번째 로그: 반경 2000에서 문 142~450개, 스캔 한 번에 10~32초. 문마다 GetTeleportCell()을 불렀는데
; Teleport 문이 아니면 "is not a teleport door" 오류를 로그에 남겨(스캔당 100개 이상) 더 느려졌다.
; 그래서 (1) 반경을 줄이고 (2) 같은 공간인지부터 확인해 대부분을 한 번의 호출로 걸러내고
; (3) GetTeleportCell() 대신 오류를 남기지 않는 GardenOfEden3.GetLoadDoorData()만 쓴다.
float fDoorScanRadius = 1200.0 const   ; 이 반경 안의 문을 모은다
float fDoorRescanMove = 500.0 const    ; 마지막 스캔 위치에서 이만큼 움직이면 다시 모은다
float fDoorAheadDistance = 500.0 const ; 진행 방향 앞쪽 이 거리 안에 문이 있고
float fDoorAheadLateral = 150.0 const  ; 진행 직선에서 옆으로 이 거리 안이면 "문으로 가는 중"으로 본다
float fDoorCloseDistance = 180.0 const ; 방향과 무관하게 이 거리 안이면 문 앞으로 본다
float fDoorMaxZDiff = 200.0 const      ; 다른 층의 문은 무시
float fDoorScanTimeout = 120.0 const   ; 스캔이 끝나지 않은 채 이 시간이 지나면 다시 시작할 수 있다
float[] fDoorX
float[] fDoorY
float[] fDoorZ
int iDoorCount = 0
bool bDoorScanValid = false
bool bDoorScanRunning = false
float fDoorScanStartTime = 0.0
float fDoorScanX = 0.0
float fDoorScanY = 0.0
bool bDoorPrevValid = false
float fDoorPrevX = 0.0
float fDoorPrevY = 0.0
bool bNearLoadDoor = false
; 문 바로 앞(fDoorCloseDistance 안)에서 이 시간 넘게 서 있으면 지터 감지를 기다리지 않고 바로 리셋(1인칭 + ResetPathing)한다.
; 2026-12-13 로그(07:39:26): 문 65 유닛 앞에서야 1인칭이 됐는데(스캔이 막 끝남) 문이 열리지 않아 24초를 서 있다가
; 지터 감지의 리셋 5초 뒤에 통과했다. 문 여는 동작이 약 3초이므로 그보다 길게 잡는다.
float fDoorStallTime = 4.0 const
; ----- 문이 없는 게이트(Autoload Door) 통과 뒤 플레이어가 안 보이는 문제 (실험 2026-12-13) -----
; Diamond City Gate, Vault 81/88 Gate 등을 AI 구동 상태로 통과하면 플레이어 몸/그림자/Pip-Boy가 모두 사라지고,
; 세이브를 다시 불러와야만 돌아온다. 사후 복구(alpha, 카메라, 3D 갱신, enable, scale 등)는 전부 효과가 없었다
; (Mors/teleport_gate_investigation.md). 그래서 복구 대신 예방을 시도한다:
; 이런 게이트는 베이스가 "Automatic Door" 플래그의 AutoloadDoor 계열(아래 3종)이다. 게이트로 들어가는 것이 보이면
; 엔진이 NPC 방식으로 통과시키기 전에 걷기를 멈추고 평범한 플레이어로서 게이트를 넘은 뒤 다시 출발한다
; (_PassAutoloadDoor()와 AutoWalk의 GATEPASS 상태 참조).
; AI 구동 중에는 조작할 때보다 훨씬 일찍(게이트에서 먼 곳에서) 캐릭터가 사라진다(사용자 관찰). 엔진의 NPC식 통과가
; 문에 닿기 전에 시작된다는 뜻이다. 2026-12-13 로그(08:19:00, 08:20:51): 반경 1200 스캔에 게이트가 처음 잡힌
; 바로 그 순간에 이미 엔진의 통과가 시작돼 손쓸 틈이 없었다. 그래서 게이트는 일반 문과 따로, 베이스 폼으로 넓게
; (fGateScanRadius) 찾아 두고 멀리서(fAutoDoorDistance) 미리 통과시킨다.
; 멀리서 작동시키므로 엉뚱한 게이트를 지나가지 않게, 목적지가 플레이어와 다른 공간에 있을 때만 한다.
float fGateScanRadius = 4000.0 const
; 엔진의 NPC식 통과는 게이트 약 800~900 유닛 앞에서 시작된다(실패 로그의 마지막 위치 기준). 샘플 한 번에
; 최대 270 유닛쯤 움직이므로 1000으로는 한 샘플 차이로 놓친다(21:00:12 로그: 발동 전에 엔진이 먼저 통과시킴).
float fAutoDoorDistance = 1500.0 const  ; 이 거리 안의 Autoload Door로 다가가고 있으면 직접 통과
float[] fGateX
float[] fGateY
ObjectReference[] GateRefs
int iGateCount = 0
bool bDstInOtherSpace = false
float fGatePrevDist = -1.0
float fAutoDoorGuardDistance = 300.0 const ; 통과 직후에는 도착 지점에서 이만큼 벗어날 때까지 다시 통과시키지 않는다(등 뒤의 짝 문으로 되돌아가지 않게)
; 2026-12-13 실험(08:54:51): AI 구동 플래그만 끄면 플레이어는 그 자리에 멈춰 선다. 게이트에 닿게 하거나
; (게이트 자리로 옮겨 놓으면 0.2초 안에 넘어간다) Activate해야 넘어간다.
ObjectReference PendingAutoDoor = None
bool bGatePassInProgress = false        ; AutoWalk의 GATEPASS가 게이트를 넘기는 중. 그동안 샘플링(지터 판정/ResetPathing)을 쉰다.
float fGatePassStartTime = 0.0
float fGatePassMaxTime = 60.0 const     ; OnGatePassDone()이 끝내 오지 않을 때 샘플링을 다시 여는 시간
bool bAutoDoorGuard = false
float fAutoDoorGuardX = 0.0
float fAutoDoorGuardY = 0.0
bool bAutoDoorBasesLoaded = false
Form AutoDoorBase1 = None
Form AutoDoorBase2 = None
Form AutoDoorBase3 = None
float fDoorIdleStartTime = -1.0
bool bDoorStallDetected = false
; 이동평균을 구하기 위한 샘플 개수. 타이머는 0.4초지만 매 틱마다 네이티브 호출 대기가 더해져
; 실제 샘플 간격은 약 0.65초다. (0.65초 * 12 = 약 8초)
int iSampleHistorySize = 12 const

; 샘플링 및 상태 추적 변수
float lastPositionX = 0.0
float lastPositionY = 0.0
float lastPositionZ = 0.0
float lastPositionYaw = 0.0
float lastSampleTime = 0.0

; 발걸음 이벤트 카운터
int currentSampleLeftFootsteps = 0
int currentSampleRightFootsteps = 0
int currentNotAlternatingCount = 0
string lastFootstep = ""
int totalFootstepCount = 0
float fMonitorStartTime = 0.0
; CollectSample()이 샘플을 버리는 경우(타이머 지연)에도 발자국 폭주는 감지해야 하므로 여기에 기록해 둔다.
bool bFootstepBurstDetected = false

; 로그 정렬용. AutoWalk.BeginNewWalkGeneration()이 걷기 세대가 바뀔 때마다 갱신한다.
int property iWalkGeneration = 0 auto hidden
; 이번 모니터 틱의 로그 태그("t=... gen=..."). ExecuteSample() 시작 시 갱신되며, 그 틱 안의 로그가 같이 쓴다.
string sTickStamp = ""
; CollectSample()이 계산한 마지막 샘플의 구간 길이/높이 변화. ([SAMPLE] 로그용, MonitorData 구조체는 세이브 호환을 위해 건드리지 않는다)
float fLastSampleDeltaTime = 0.0
float fLastSampleDeltaZ = 0.0

; 이동평균 보관용 순환 배열 및 인덱스
MonitorData[] sampleHistory
int sampleHistoryIndex = 0
int validSampleCount = 0
; 버려진 샘플(Abnormal deltaTime: 지도/메뉴로 게임이 멈춘 구간 등)의 길이(초).
; 다음에 저장되는 샘플의 "직전 공백"으로 sampleGapBefore에 기록해, 이동평균 창의 시간에서 뺀다.
; (MonitorData 구조체는 세이브 호환 때문에 바꿀 수 없어 같은 인덱스의 별도 배열로 둔다.)
float fPendingGapTime = 0.0
float[] sampleGapBefore
; 제자리에 서 있는 샘플이 연속으로 이어진 시간(초). 움직이거나 ResetPositionHistory()가 불리면 0으로 돌아간다.
float fIdleAccumTime = 0.0
; 한 샘플의 이동 속도(유닛/초)가 이 값을 넘으면 순간이동으로 보고 버린다. 달리기는 약 370, 로그에서 본 게이트 통과는 약 45000.
float fTeleportSpeedThreshold = 3000.0 const
; 이 시간 넘게 계속 서 있으면 막힌 것으로 본다. 경로 탐색으로 4~12초 서 있는 것은 정상이므로 그보다 넉넉하게 잡는다.
; (예전에는 이동평균 창이 차는 약 9초 만에 지터로 판정됐다.)
; 로그에서 본 "서 있다가 스스로 출발한" 최장 시간은 약 9초(R1.log), 재출발 포함 약 12초(A5.log)였다.
; 20초로 두었더니 바위에 걸렸을 때 복구가 늦다는 느낌이 있어 14초로 줄였다. TODO: 로그를 더 모아 조정
float fIdleStuckTimeout = 14.0 const
; 걷다가 멈춘 경우의 판정 시간. 출발/재출발/ResetPathing/목적지 갱신 직후에는 경로 탐색으로 오래 서 있을 수 있어
; fIdleStuckTimeout(14초)을 쓰지만, 이미 잘 걷던 중(이동 샘플 iIdleMidWalkMinMoves개 이상)에 멈춘 것은
; 장애물에 걸린 경우가 대부분이라 더 빨리 판정한다. 가구가 모인 곳에서 매번 14초를 꼬박 기다리는 것이
; 탈출 시간의 대부분이었다(2026-12-06). 로그에서 걷던 중 섰다가 스스로 다시 출발한 최장 시간은 약 6초.
float fIdleStuckTimeoutMidWalk = 9.0 const
int iIdleMidWalkMinMoves = 3 const
float fIdleMidWalkMoveSpeed = 40.0 const
int iMovesSinceRestart = 0
; 모니터를 시작한 직후의 첫 샘플은 간격이 0.04초쯤이라 속도(거리/시간)가 터무니없이 크게 나온다.
; (E1 로그 07:36:51: dt=0.0, dist=10 → 속도 250) 이런 샘플을 "정상 이동"으로 세면 출발 1초 만에 3인칭으로
; 복귀하거나, 거의 걷지도 않았는데 "걷던 중"으로 분류된다. 속도로 이동 여부를 셀 때는 이 길이 이상인 샘플만 쓴다.
float fMinSampleTimeForSpeed = 0.3 const
; ResetPathing() 직후의 유예 시간(초). 리셋 직후에는 캐릭터가 멈췄다가 새 경로 쪽으로 몸을 돌린 뒤 출발하는데,
; 제자리 회전의 발 디딤이 "Limp burst"로 잡히거나(E1 로그 02:13:27: 3인칭 복귀 리셋 2.7초 뒤),
; 이 구간이 이동평균 창에 섞여 창이 차자마자 속도 미달로 판정돼(Papyrus.0 로그 02:27:43: 출발 4초 만에 jitterCase=4)
; 방향을 잡고 출발하려는 순간 다시 리셋이 걸렸다. 유예 중의 샘플은 창에 넣지 않고 폭주 판정도 하지 않는다.
; 로그에서 리셋 뒤 다시 움직이기까지 2~2.7초 걸렸다.
float fPostResetGraceTime = 3.0 const
float fLastPathingResetTime = 0.0
; 제자리 정지 판정(fIdleStuckTimeout)을 잠시 보류하는 구간. HoldIdleCheck() 참조.
float fIdleHoldStartTime = 0.0
float fIdleHoldDuration = 0.0

; Footstep check 상태
int property iFootstepCheckPhase = 0 auto hidden	; 0: not checking, 1: waiting for stabilize, 2: checking, 3: finished
float fFootstepCheckStartTime = 0.0
bool bFootstepCheckRateDropped = false	; 판정 구간 동안 발자국 rate가 기대치 아래로 떨어진 적이 있는지
bool bFootstepCheckDeferred = false		; 이동 부족으로 판정 보류 중인지 (로그 중복 방지용)

int iLastCheckedWalkSpeed = -1

Event OnInit()
	Debug.Trace("AutoWalk: [MONITOR] OnInit.", 1)
EndEvent

Event OnQuestInit()
	Debug.Trace("AutoWalk: [MONITOR] OnQuestInit.", 1)
	RegisterForRemoteEvent(PlayerRef, "OnPlayerLoadGame")
	; 인벤토리 무게 변화 감지: OnItemAdded/OnItemRemoved로 즉시 과적 상태를 재계산한다.
	; AddInventoryEventFilter(None)가 없으면 이벤트가 수신되지 않는다. (EffortlessMovementControl 패턴)
	RegisterForRemoteEvent(PlayerRef, "OnItemAdded")
	RegisterForRemoteEvent(PlayerRef, "OnItemRemoved")
	AddInventoryEventFilter(None)
	OnGameLoad()
EndEvent

Event Actor.OnPlayerLoadGame(Actor sender)
	OnGameLoad()
EndEvent

function OnGameLoad()
	SpeedMultAV = Game.GetFormFromFile(0x000002DA, "Fallout4.esm") as ActorValue
	if SpeedMultAV == None
		Debug.Trace("AutoWalk: [MONITOR] Failed to load SpeedMult ActorValue.", 1)
	endif

	bWalkFootstepChecked = SUP_F4SE.ModLocalDataGetInt("Mors:AutoWalk", "bWalkFootstepChecked") as bool
	bFastWalkFootstepChecked = SUP_F4SE.ModLocalDataGetInt("Mors:AutoWalk", "bFastWalkFootstepChecked") as bool
	bJogFootstepChecked = SUP_F4SE.ModLocalDataGetInt("Mors:AutoWalk", "bJogFootstepChecked") as bool
	bRunFootstepChecked = SUP_F4SE.ModLocalDataGetInt("Mors:AutoWalk", "bRunFootstepChecked") as bool
	bWalkFootstepSupported = SUP_F4SE.ModLocalDataGetInt("Mors:AutoWalk", "bWalkFootstepSupported") as bool
	bFastWalkFootstepSupported = SUP_F4SE.ModLocalDataGetInt("Mors:AutoWalk", "bFastWalkFootstepSupported") as bool
	bJogFootstepSupported = SUP_F4SE.ModLocalDataGetInt("Mors:AutoWalk", "bJogFootstepSupported") as bool
	bRunFootstepSupported = SUP_F4SE.ModLocalDataGetInt("Mors:AutoWalk", "bRunFootstepSupported") as bool

	Debug.Trace("AutoWalk: [MONITOR] OnPlayerLoadGame(): Anim Checked: " + bWalkFootstepChecked + ", " + bFastWalkFootstepChecked +\
				 ", " + bJogFootstepChecked + ", " + bRunFootstepChecked + \
				" Anim Supported: " + bWalkFootstepSupported + ", " + bFastWalkFootstepSupported + ", " + bJogFootstepSupported + \
				", " + bRunFootstepSupported, 1)

	ResetFootstepCheckPhase()

	; TODO: List all plugins which uses InputEnableLayer.EnableRunning(false)
	;       to resolve conflicts.
	EffortlessMovementControl = Game.GetFormFromFile(0x801, "EffortlessMovementControl.esl") as Rochet2:EffortlessMovementControlQuestScript 
	If (EffortlessMovementControl != None)
		if SUP_F4SE.ModLocalDataGetInt("Mors:AutoWalk", "bEffortlessMovementControlDetected") as bool == false
			Debug.Notification("AutoWalk: EffortlessMovementControl detected.")
			SUP_F4SE.ModLocalDataSetInt("Mors:AutoWalk", "bEffortlessMovementControlDetected", 1)
		endif
	endif

	bHasNotifiedSpeedHandicap = false

	;TODO: 모드 재설치 후에는 아래 이벤트 틍록 삭제. OnQuestInit에서 할 예정.
	RegisterForRemoteEvent(PlayerRef, "OnItemAdded")
	RegisterForRemoteEvent(PlayerRef, "OnItemRemoved")
	AddInventoryEventFilter(None)
EndFunction

Function UpdateWalkSpeed(int newWalkSpeed)
	WalkSpeedSave = newWalkSpeed
	bWalkSpeedRestoreScheduled = false
EndFunction

bool function IsOverEncumbered()
	; TODO: 플레이어가 Strong Back을 가지고 있을 때 어떻게 되는지 확인
	If PlayerRef == None
		return false
	EndIf
	float max = PlayerRef.GetValue(CarryWeight)
	float curr = PlayerRef.GetInventoryWeight()
	Debug.Trace("AutoWalk: IsOverEncumbered(): CarryWeight=" + max + ", InventoryWeight=" + curr, 1)
	bool bRet =  curr > max
	if !bRet
		; 다리 절단(절뚝) 시 이동이 제한되므로 과적과 동일하게 취급한다.
		; Right/LeftMobilityCondition은 값이 0 이하(망가짐)면 절뚝거리는 애니메이션이 나온다.
		float leftLeg = PlayerRef.GetValue(LeftMobilityCondition)
		float rightLeg = PlayerRef.GetValue(RightMobilityCondition)
		bRet = (leftLeg <= 0.0) || (rightLeg <= 0.0)
		if bRet
			Debug.Trace("AutoWalk: IsOverEncumbered(): Limping detected (Left=" + leftLeg + ", Right=" + rightLeg + "), treated as overencumbered.", 1)
		endif
	endif
	Return bRet
endfunction

; 인벤토리 무게 변화 이벤트가 올 때마다 과적 상태를 즉시 재계산한다.
Event ObjectReference.OnItemAdded(ObjectReference akSender, Form akBaseItem, int aiItemCount, ObjectReference akItemReference, ObjectReference akSourceContainer)
	CancelTimer(TIMER_OVER_ENCUMBRANCE_CHECK)
	StartTimer(0.5, TIMER_OVER_ENCUMBRANCE_CHECK)
EndEvent

Event ObjectReference.OnItemRemoved(ObjectReference akSender, Form akBaseItem, int aiItemCount, ObjectReference akItemReference, ObjectReference akDestContainer)
	CancelTimer(TIMER_OVER_ENCUMBRANCE_CHECK)
	StartTimer(0.5, TIMER_OVER_ENCUMBRANCE_CHECK)
EndEvent

; 과적 전이를 감지해 걷기 속도를 제어한다. 발자국 검사(진단) 중(iFootstepCheckPhase>0)에는
; WalkSpeed를 조작하지 않는다. OnItemAdded/OnItemRemoved 이벤트와 OnTimer의 안전망 폴링이 공용 호출한다.
function CheckEncumbranceState()
	if !bIsPreparedForWalking
		return
	endif
	if iFootstepCheckPhase > 0
		return
	endif
	bool bNewOver = IsOverEncumbered()
	if bNewOver != bLastOverEncumbered
		if bNewOver
			; 과적 시작: 이동 속도를 WalkSpeed 0으로 강제해 런/조그 애니메이션
			; 발자국 rate 불일치로 인한 거짓 jitter를 막는다.
			bLastOverEncumbered = true
			if AutoWalkScript.WalkSpeed != 0
				WalkSpeedSave = AutoWalkScript.WalkSpeed
				AutoWalkScript.WalkSpeed = 0
			endif
			if AutoWalkInputLayer != None
				AutoWalkInputLayer.EnableRunning(false)
				AutoWalkInputLayer.EnableSprinting(false)
			endif
			ResetPositionHistory()
			ResetFootstepCounters()
			validSampleCount = 0
			sampleHistoryIndex = 0
			Debug.Trace("AutoWalk: [MONITOR] Player became overencumbered. Forcing WalkSpeed 0.", 1)
			if !bHasNotifiedEncumbrance
				bHasNotifiedEncumbrance = true
				Debug.Notification("AutoWalk: Overencumbered - slowed to walking speed.")
			endif
		else
			; 과적 해제: 원래 걷기 속도로 복원한다.
			bLastOverEncumbered = false
			if AutoWalkScript.WalkSpeed != WalkSpeedSave
				AutoWalkScript.WalkSpeed = WalkSpeedSave
				ResetPathing(force1stPerson = false, withIdle = false)
			endif
			if AutoWalkInputLayer != None
				if GetExpectedRunning(WalkSpeedSave, true)
					AutoWalkInputLayer.EnableRunning(true)
					AutoWalkInputLayer.EnableSprinting(true)
				else
					AutoWalkInputLayer.EnableRunning(false)
					AutoWalkInputLayer.EnableSprinting(false)
				endif
			endif
			ResetPositionHistory()
			ResetFootstepCounters()
			validSampleCount = 0
			sampleHistoryIndex = 0
			Debug.Trace("AutoWalk: [MONITOR] Player became unencumbered. Restoring WalkSpeed to " + WalkSpeedSave, 1)
		endif
		bOverEncumbered = bLastOverEncumbered
	endif
EndFunction

function _ChangeWalkSpeed(int newSpeed)
	if AutoWalkScript.WalkSpeed != newSpeed
		Debug.Trace("AutoWalk: ChangeWalkSpeed(): Changing WalkSpeed from " + AutoWalkScript.WalkSpeed + " to " + newSpeed, 1)
		WalkSpeedSave = AutoWalkScript.WalkSpeed
		AutoWalkScript.WalkSpeed = newSpeed
		ResetPathing(force1stPerson = false, withIdle = false)
	else
		Debug.Trace("AutoWalk: ChangeWalkSpeed(): WalkSpeed is already " + AutoWalkScript.WalkSpeed + ", no change needed.", 1)
	endif
	; InputEnableLayer의 run/sprint 상태를 현재 WalkSpeed에 맞춘다. 속도가 변하지 않아도 footstep check 시작 시에는 반드시 호출해야 한다.
	if AutoWalkInputLayer != None
		if GetExpectedRunning(newSpeed, true)
			Debug.Trace("AutoWalk: ChangeWalkSpeed(): Enabling running and sprinting for WalkSpeed=" + newSpeed, 1)
			AutoWalkInputLayer.EnableRunning(true)
			AutoWalkInputLayer.EnableSprinting(true)
		else
			Debug.Trace("AutoWalk: ChangeWalkSpeed(): Disabling running and sprinting for WalkSpeed=" + newSpeed, 1)
			AutoWalkInputLayer.EnableRunning(false)
			AutoWalkInputLayer.EnableSprinting(false)
		endif
	endif
endfunction

Function PrepareForWalking()
	Debug.Trace("AutoWalk: [MONITOR] PrepareForWalking()", 1)
	bIsPreparedForWalking = true
	bWalkSpeedRestoreScheduled = false
	; 새 걷기가 시작될 때만 재시도 카운터를 초기화한다. StartMonitoring()에서 초기화하면
	; 지터 감지 후 ResetPathingTryCount += 1 직후 리셋되어 카운트가 쌓이지 않는다.
	ResetPathingTryCount = 0
	LastResetPathingTime = Utility.GetCurrentRealTime()
	if EffortlessMovementControl != None
		bWasUsingEffortlessMovementControl = MCM.GetModSettingBool("EffortlessMovementControl", "bIsModEnabled:General")
		if bWasUsingEffortlessMovementControl
			;Debug.Notification("AutoWalk: Disabling EffortlessMovementControl...")
			EffortlessMovementControl.SetIsModEnabled(false)
		endif
	endif

	if AutoWalkInputLayer == None
		Debug.Trace("AutoWalk: PrepareForWalking(): Creating AutoWalkInputLayer", 1)
		AutoWalkInputLayer = InputEnableLayer.Create()
	endif
	fSpeedMultSave = PlayerRef.GetValue(SpeedMultAV)
	fSpeedMultBaseSave = PlayerRef.GetBaseValue(SpeedMultAV)
	if fSpeedMultSave < 100.0
		float externalPenalty = fSpeedMultBaseSave - fSpeedMultSave
		if externalPenalty > PENALTY_NOTIFY_THRESHOLD && !bHasNotifiedSpeedHandicap
			Debug.Notification("AutoWalk: Walk speed is being altered by another mod (e.g. limb injury effects). AutoWalk may behave unexpectedly.")
			bHasNotifiedSpeedHandicap = true
		endif
		if SpeedMultBuffSpell != None
			; base를 건드리지 않도록 Spell(임시 +100)을 적용한 뒤 DamageValue로 정확히 100으로 조정한다.(100을 더한 후 100을 초과하는 만큼 DamageValue)
			Debug.Trace("AutoWalk: PrepareForWalking(): Before SpeedMultBuffSpell: fSpeedMultSave=" + fSpeedMultSave + ", fSpeedMultBaseSave=" + fSpeedMultBaseSave+", externalPenalty=" + externalPenalty, 1)
			PlayerRef.AddSpell(SpeedMultBuffSpell, false)
			Utility.Wait(0.1)  ; 엔진이 액티브 이펙트를 실제로 적용할 시간을 줌
			fSpeedMultNormalizeDamage = PlayerRef.GetValue(SpeedMultAV) - 100.0
			if fSpeedMultNormalizeDamage > 0.0
				PlayerRef.DamageValue(SpeedMultAV, fSpeedMultNormalizeDamage)
				Debug.Trace("AutoWalk: PrepareForWalking(): After SpeedMultBuffSpell + DamageValue: SpeedMult=" + PlayerRef.GetValue(SpeedMultAV) + ", BaseValue=" + PlayerRef.GetBaseValue(SpeedMultAV), 1)
			else
				Debug.Trace("AutoWalk: PrepareForWalking(): Something is wrong with SpeedMultBuffSpell!", 1)
			endif
			bSpeedMultNormalizedBySpell = true
		else
			Debug.Trace("AutoWalk: PrepareForWalking(): SpeedMultBuffSpell is not assigned. Falling back to SetValue normalization.", 1)
			; externalPenalty = 현재 Base와 실제 체감값의 차이 = BLD 등이 깎아먹고 있는 총량
			float targetBase = 100.0 + externalPenalty
			Debug.Trace("AutoWalk: PrepareForWalking(): fSpeedMultSave=" + fSpeedMultSave + ", externalPenalty=" + externalPenalty + ", targetBase=" + targetBase, 1)
			PlayerRef.SetValue(SpeedMultAV, targetBase)
			Debug.Trace("AutoWalk: PrepareForWalking(): After correction: SpeedMult=" + PlayerRef.GetValue(SpeedMultAV) + ", BaseValue=" + PlayerRef.GetBaseValue(SpeedMultAV), 1)
		endif
	endif

	if bUseAnimationFootstepCheck == false
		ResetFootstepCheckResults()
	endif

	; 소파/의자에 앉은 채로 자동이동을 시작하면, 게임이 플레이어를 강제로 일어나게 해도
	; 앉을 때 뜬 HUD 프롬프트("T) WAIT")가 갱신되지 않아 화면에 그대로 남는다.
	; 출발 전에 furniture를 Activate해 "정상적으로 일어나기(exit furniture)"를 수행하여
	; 프롬프트를 확실히 지운다. (furniture를 Activate하는 것이 게임의 exit 동작이다.)
	ObjectReference sittingFurniture = PlayerRef.GetFurnitureReference()
	if sittingFurniture != None || PlayerRef.GetSitState() != 0
		Debug.Trace("AutoWalk: PrepareForWalking(): Player is seated (furniture=" + sittingFurniture + ", sitState=" + PlayerRef.GetSitState() + "). Forcing get-up.", 1)
		if sittingFurniture != None
			sittingFurniture.Activate(PlayerRef)
		endif
		; 대기 메뉴가 열려 있으면 함께 닫는다.
		if UI.IsMenuOpen("SleepWaitMenu")
			UI.CloseMenu("SleepWaitMenu")
		endif
		; 완전히 일어날 때까지(최대 5초) 기다린 뒤 길찾기를 시작한다.
		; 일어나기 전에 AI 이동(SetPlayerAIDriven)을 시작하면 일어나기가 멈춰
		; 제자리 걸음(지터)이 발생하고 ResetPathing이 반복된다.
		int iGetUpWait = 0
		while (PlayerRef.GetSitState() != 0 || PlayerRef.GetFurnitureReference() != None) && iGetUpWait < 50
			Utility.Wait(0.1)
			iGetUpWait += 1
		endWhile
		Debug.Trace("AutoWalk: PrepareForWalking(): After get-up: sitState=" + PlayerRef.GetSitState() + ", furniture=" + PlayerRef.GetFurnitureReference() + ", waited=" + (iGetUpWait * 0.1) + "s", 1)
	endif

	; True Third Person(F4SE, nexus 109159) 등 무기를 항상 relaxed 상태로 유지하는 모드에서는
	; 걷기 시작 시 무기가 drawn 상태이면 Travel 패키지가 출발하지 못하고 제자리 걸음(걷기 루프)이
	; 발생한다. 출발 전에 RaiderSheath idle로 무기를 강제로 sheath(holster) 상태로 전환한다.
	if PlayerRef.IsWeaponDrawn()
		Debug.Trace("AutoWalk: PrepareForWalking(): Weapon drawn at start. Forcing sheathe.", 1)
		_ForceSheatheWeapon()
	endif

	; 걷는 동안 VATS/무기 꺼내기 입력을 막는다. (DrawWeapon=1 travel style에서는 무기를 든 채 걸어야 하므로 막지 않는다)
	if AutoWalkCombatInputLayer == None && AutoWalkScript.DrawWeapon == 0
		Debug.Trace("AutoWalk: PrepareForWalking(): Creating AutoWalkCombatInputLayer (VATS/fighting disabled)", 1)
		AutoWalkCombatInputLayer = InputEnableLayer.Create()
		AutoWalkCombatInputLayer.EnableVATS(false)
		AutoWalkCombatInputLayer.EnableFighting(false)
	endif
	fLastWeaponSheatheTime = 0.0

	; 발자국 이벤트가 지원되면 jitter 감지를 더 안정적으로 할 수 있다.
	; 지원되지 않으면 다른 통계치에만 의존해야 한다. 
	; 발자국 이벤트가 지원되지 않는 불리한 상황이라면 걷기 시작시 카메라를 정렬한다.
	; NOTE: 예전에는 PlayerRef.DrawWeapon()으로 무기 드로우 애니메이션을 이용해 카메라와
	;       플레이어를 목적지 방향으로 정렬했지만, True Third Person(F4SE, nexus 109159)
	;       처럼 weapon draw 상태에서도 카메라를 자유롭게 돌릴 수 있게 하는 모드가 등장했다. 그래서 항상 1인칭으로 강제 전환해
	;       정렬한 뒤, 3인칭으로 복귀한다(_Request3rdPersonRestore 참조).
	;
	; 2026.11.1 걷기 시작시 무조건 First Person으로 강제 전환하도록 바꾼다. 목표물 또는 근접 navmesh와 반대방향을 바라보고 있을 경우 발생하는 진동 등 이상행동 예방.
	;if !AreAllFootstepChecksDone() || !IsFootstepSupported(0) || !IsFootstepSupported(1) || !IsFootstepSupported(2) || !IsFootstepSupported(3)
		if GardenOfEden.Is3rdPersonVisible()
			Game.ForceFirstPerson()
			_Request3rdPersonRestore()
		endif
	;endif

	if bUseAnimationFootstepCheck
		RegisterForAnimationEvent(PlayerRef, "FootLeft")
		RegisterForAnimationEvent(PlayerRef, "FootRight")

		if AreAllFootstepChecksDone()
			Debug.Trace("AutoWalk: PrepareForWalking(): All footstep checks already completed. Setting WalkSpeed to 0", 1)
			_ChangeWalkSpeed(0); 걷기 시작시 지터를  최소화하기 위해 0으로 바꿨다가 유저가 설정한 WalkSpeed로 복원하도록 한다.
			if IsOverEncumbered() == false
				Debug.Trace("AutoWalk: PrepareForWalking(): WalkSpeed set to 0, scheduling restoration to " + WalkSpeedSave, 1)
				StartTimer(1.0, TIMER_RESTORE_WALK_SPEED)
			else
				Debug.Trace("AutoWalk: PrepareForWalking(): WalkSpeed set to 0 from " + WalkSpeedSave + ", walkspeed will not be restored until autowalk stop", 1)
			endif
		elseif AutoWalkScript.Sneak == 1
			; 은신(sneak) 모드로 출발하면 발자국 진단을 이번 걷기에서는 하지 않는다.
			; - 은신 애니메이션은 발자국 rate가 서서 걷기와 달라 진단 결과가 오염된다.
			; - 진단이 WalkSpeed를 1/3으로 바꾸면 은신 상태에서는 IsRunning()이 계속 false라
			;   phase 1에서 영원히 진행되지 않고(IsRunning != ExpectedRunning) 진단 중에는 Sneak 키도 무시되어 빠져나올 수 없었다.
			; 진단은 은신하지 않은 다음 걷기에서 수행한다.
			Debug.Trace("AutoWalk: PrepareForWalking(): Sneak mode. Postponing footstep check until a non-sneak walk.", 1)
			if IsOverEncumbered()
				_ChangeWalkSpeed(0)
			endif
		else
			bool bOver = IsOverEncumbered()
			if bOver == false
				int nextSpeed = FindNextUncheckedFootstepSpeed(0)
				iFootstepCheckPhase = 1
				; 현재 WalkSpeed를 나중에 복원할 수 있도록 저장. _ChangeWalkSpeed()에서도 저장하지만,
				; 현재 속도가 nextSpeed와 같으면 _ChangeWalkSpeed()가 호출되지 않으므로 여기서 미리 저장한다.
				WalkSpeedSave = AutoWalkScript.WalkSpeed
				bWalkSpeedRestoreScheduled = true
				Debug.Trace("AutoWalk: PrepareForWalking(): Footstep check for WalkSpeed=" + nextSpeed + " not done, setting WalkSpeed=" + nextSpeed, 1)
				_ChangeWalkSpeed(nextSpeed)
			else
				; 과적 중에는 WalkSpeed 0이 강제되므로 그 속도에서만 진단 가능하다.
				; 걷기(0) 진단이 아직 안 끝났으면 WalkSpeed 0으로 진단을 진행하고,
				; 1/2/3 속도 진단은 과적이 풀린 후 새 걷기에서 수행하도록 남겨둔다.
				_ChangeWalkSpeed(0)
				if bWalkFootstepChecked
					Debug.Trace("AutoWalk: PrepareForWalking(): Overencumbered, WalkSpeed 0 footstep check already done.", 1)
				else
					Debug.Trace("AutoWalk: PrepareForWalking(): Overencumbered, starting footstep check at WalkSpeed 0.", 1)
					; 과적이므로 _ChangeWalkSpeed(0) 후 WalkSpeedSave를 덮어쓰지 않는다.
					; (WalkSpeedSave는 _ChangeWalkSpeed()에 의해 과적 전 속도로 저장되어 있다)
					bWalkSpeedRestoreScheduled = false
					iFootstepCheckPhase = 1
				endif
			endif
		endif
	else
		if IsOverEncumbered()
			_ChangeWalkSpeed(0)
		endif
	endif
	; 과적 초기 상태를 기록해 전이 감지(이벤트/폴링)가 걷기 시작 시점을 기준으로 헛돌지 않게 한다.
	bLastOverEncumbered = IsOverEncumbered()
	bOverEncumbered = bLastOverEncumbered
	LastEncumbranceCheckTime = Utility.GetCurrentRealTime()
	bHasNotifiedEncumbrance = false
	StartMonitoring()
EndFunction

Function CleanupAfterWalking()
	Debug.Trace("AutoWalk: [MONITOR] CleanupAfterWalking()", 1)
	if !bIsPreparedForWalking
		CancelTimer(TIMER_MONITOR_JITTER)
		CancelTimer(TIMER_RESTORE_WALK_SPEED)
		_Restore3rdPersonNow("walk ended")
		CancelTimer(TIMER_RESTORE_3RD_PERSON)
		CancelTimer(TIMER_OVER_ENCUMBRANCE_CHECK)
		_DeleteCombatInputLayer()
		return
	endif

	; 정리 도중 Utility.Wait 등으로 스크립트 락이 풀리면, 이미 큐에 들어가 있던 타이머 이벤트가 끼어들어
	; ResetPathing()을 호출할 수 있다. 그래서 정리를 시작하는 즉시 내려서 ResetPathing()의 가드가 막도록 한다.
	bIsPreparedForWalking = false
	CancelTimer(TIMER_MONITOR_JITTER)
	CancelTimer(TIMER_RESTORE_WALK_SPEED)
	; 3인칭 복귀를 기다리던 중에 걷기가 끝났으면 바로 되돌린다. (타이머만 취소하면 1인칭에 남는다.)
	_Restore3rdPersonNow("walk ended")
	CancelTimer(TIMER_RESTORE_3RD_PERSON)
	CancelTimer(TIMER_OVER_ENCUMBRANCE_CHECK)
	if AutoWalkScript.WalkSpeed != WalkSpeedSave
		Debug.Trace("AutoWalk: CleanupAfterWalking(): Restoring WalkSpeed to " + WalkSpeedSave, 1)
		AutoWalkScript.WalkSpeed = WalkSpeedSave
	endif

	if bWasUsingEffortlessMovementControl
		;Debug.Notification("AutoWalk: Restoring EffortlessMovementControl...")
		EffortlessMovementControl.SetIsModEnabled(true)
	endif

	; PrepareForWalking()에서 정규화한 SpeedMult를 원래 현재값으로 복원한다.
	if fSpeedMultSave < 100.0
		if bSpeedMultNormalizedBySpell
			if SpeedMultBuffSpell != None
				PlayerRef.RestoreValue(SpeedMultAV, fSpeedMultNormalizeDamage)
				PlayerRef.RemoveSpell(SpeedMultBuffSpell)
				Utility.Wait(0.1)
				bSpeedMultNormalizedBySpell = false
				Debug.Trace("AutoWalk: CleanupAfterWalking(): After spell restore: SpeedMult=" + PlayerRef.GetValue(SpeedMultAV) + ", BaseValue=" + PlayerRef.GetBaseValue(SpeedMultAV), 1)
			endif
		else
			float externalPenalty = fSpeedMultBaseSave - fSpeedMultSave
			float targetBase = fSpeedMultSave + externalPenalty
			Debug.Trace("AutoWalk: CleanupAfterWalking(): fSpeedMultSave=" + fSpeedMultSave + ", externalPenalty=" + externalPenalty + ", targetBase=" + targetBase, 1)
			PlayerRef.SetValue(SpeedMultAV, targetBase)
			Debug.Trace("AutoWalk: CleanupAfterWalking(): After restore: SpeedMult=" + PlayerRef.GetValue(SpeedMultAV) + ", BaseValue=" + PlayerRef.GetBaseValue(SpeedMultAV), 1)
		endif
	endif

	if AutoWalkInputLayer != None
		Debug.Trace("AutoWalk: CleanupAfterWalking(): Deleting AutoWalkInputLayer", 1)
		AutoWalkInputLayer.EnableRunning(true)
		AutoWalkInputLayer.EnableSprinting(true)
		AutoWalkInputLayer.Delete()
		AutoWalkInputLayer = None
	endif
	_DeleteCombatInputLayer()

	UnregisterForAnimationEvent(PlayerRef, "FootLeft")
	UnregisterForAnimationEvent(PlayerRef, "FootRight")
	bWalkSpeedRestoreScheduled = false
	bIsPreparedForWalking = false
	bWasUsingEffortlessMovementControl = false
	StopMonitoring()
	ResetFootstepCheckPhase()
EndFunction

Function StartMonitoring()
	; 문 근처 판정은 걷기마다 새로 시작한다(모아 둔 문 좌표는 위치가 맞으면 그대로 쓴다).
	bDoorPrevValid = false
	bNearLoadDoor = false
	fDoorIdleStartTime = -1.0
	bDoorStallDetected = false
	PendingAutoDoor = None
	ResetPositionHistory()
	ResetFootstepCounters()
	fMonitorStartTime = lastSampleTime
	; 샘플 창을 비웠으므로 측정 중(phase 2)이던 발자국 진단도 처음부터 다시 잰다.
	; 시작 시각을 그대로 두면 창이 다시 차는 동안(약 5초) _ProcessFootstepCheck()가 호출되지 않다가
	; 'interrupted by pause' 판정(경과 > fFootstepCheckDuration*2)에 걸려 진단이 조용히 끝나 버린다.
	; (ResetPathing 후 진단이 이어지지 않고 WalkSpeed가 진단용 속도로 남으며 Forward/Back 키가 풀리던 문제)
	if iFootstepCheckPhase == 2
		Debug.Trace("AutoWalk: [MONITOR] StartMonitoring(): Footstep check in progress. Restarting check from phase 1.", 1)
		iFootstepCheckPhase = 1
		fFootstepCheckStartTime = 0.0
	endif
	; ResetPathingTryCount/LastResetPathingTime는 여기서 초기화하지 않는다.
	; 지터 감지 후 +=1 직후 이 함수가 호출되어 카운트가 매번 0으로 리셋된다. 초기화는 PrepareForWalking()에서만 수행.
	CancelTimer(TIMER_MONITOR_JITTER)
	; ResetPathing, PrepareForWalking에서 걸어논 타이머를 덮어놓고 캔슬시키면 안된다
	; CancelTimer(TIMER_RESTORE_WALK_SPEED)
	; CancelTimer(TIMER_RESTORE_3RD_PERSON)
	StartTimer(fMonitorInterval, TIMER_MONITOR_JITTER)
	Debug.Trace("AutoWalk: [MONITOR] " + _Stamp() + " Jitter & Footstep Monitoring Started.", 1)
EndFunction

Function StopMonitoring()
	CancelTimer(TIMER_MONITOR_JITTER)
	; CancelTimer(TIMER_RESTORE_WALK_SPEED)
	; CancelTimer(TIMER_RESTORE_3RD_PERSON)
	float totalTime = Utility.GetCurrentRealTime() - fMonitorStartTime
	float avgStepRate = 0.0
	if totalTime > 0.0
		avgStepRate = totalFootstepCount / totalTime
	endif
	Debug.Trace("AutoWalk: [MONITOR] " + _Stamp() + " Stopped. Total Walking Time: " + totalTime + "s, Total Steps: " + totalFootstepCount + ", Avg Steps/Sec: " + avgStepRate, 1)
EndFunction

Function ResetFootstepCheckPhase()
	iFootstepCheckPhase = 0
	fFootstepCheckStartTime = 0.0
EndFunction

; 진행 중인 발자국 진단을 중단하고, 진단 때문에 바꿔둔 WalkSpeed를 유저 설정으로 되돌린다.
; (이미 통과한 속도의 결과는 지우지 않는다. 결과는 완료 시점에만 기록되므로 진행 중이던 속도는 다음 걷기에서 다시 진단한다)
; bResetPathing: 속도를 되돌린 뒤 길찾기를 재시작할지. 호출자가 곧바로 RESTARTING으로 Scene을 재시작한다면 false.
Function AbortFootstepCheck(bool bResetPathing)
	if iFootstepCheckPhase == 0
		return
	endif
	Debug.Trace("AutoWalk: [MONITOR] AbortFootstepCheck(): phase=" + iFootstepCheckPhase + ", WalkSpeed=" + AutoWalkScript.WalkSpeed + ", WalkSpeedSave=" + WalkSpeedSave + ", bWalkSpeedRestoreScheduled=" + bWalkSpeedRestoreScheduled, 1)
	ResetFootstepCheckPhase()
	; 과적 중 진단(bWalkSpeedRestoreScheduled=false)이면 WalkSpeed 0 강제를 유지해야 하므로 되돌리지 않는다.
	if !bWalkSpeedRestoreScheduled
		return
	endif
	; TIMER_RESTORE_WALK_SPEED와 같은 복원을 즉시 수행한다.
	bWalkSpeedRestoreScheduled = false
	CancelTimer(TIMER_RESTORE_WALK_SPEED)
	if AutoWalkInputLayer != None
		AutoWalkInputLayer.EnableRunning(true)
		AutoWalkInputLayer.EnableSprinting(true)
		AutoWalkInputLayer.Delete()
		AutoWalkInputLayer = None
	endif
	if AutoWalkScript.WalkSpeed != WalkSpeedSave
		Debug.Trace("AutoWalk: [MONITOR] AbortFootstepCheck(): Restoring WalkSpeed to " + WalkSpeedSave, 1)
		AutoWalkScript.WalkSpeed = WalkSpeedSave
		if bResetPathing
			ResetPathing(force1stPerson = false, withIdle = false)
		endif
	endif
EndFunction

Function _DeleteCombatInputLayer()
	if AutoWalkCombatInputLayer != None
		Debug.Trace("AutoWalk: Deleting AutoWalkCombatInputLayer", 1)
		AutoWalkCombatInputLayer.EnableVATS(true)
		AutoWalkCombatInputLayer.EnableFighting(true)
		AutoWalkCombatInputLayer.Delete()
		AutoWalkCombatInputLayer = None
	endif
EndFunction

; RaiderSheath idle로 무기를 강제로 집어넣고, IsWeaponDrawn()이 false가 될 때까지 최대 1초 기다린다.
; 집어넣었으면 true.
bool Function _ForceSheatheWeapon()
	; Fallout4.esm의 RaiderSheath idle (무기 집어넣기)
	Idle sheatheIdle = Game.GetForm(0x00017ADD) as Idle
	if !sheatheIdle
		return false
	endif
	PlayerRef.PlayIdle(sheatheIdle)
	int iSheatheWait = 0
	while PlayerRef.IsWeaponDrawn() && iSheatheWait < 10
		Utility.Wait(0.1)
		iSheatheWait += 1
	endWhile
	Debug.Trace("AutoWalk: _ForceSheatheWeapon(): After sheathe: IsWeaponDrawn=" + PlayerRef.IsWeaponDrawn() + ", waited=" + (iSheatheWait * 0.1) + "s", 1)
	return !PlayerRef.IsWeaponDrawn()
EndFunction

; 걷는 도중 무기가 drawn 상태가 되면(VATS 키, 다른 모드 등) True Third Person 환경에서 path finder가
; 제자리 걸음/혼란을 일으킨다. 입력 레이어로 막지 못한 경우를 위한 안전망: 무기를 집어넣고 길찾기를 재시작한다.
; 처리했으면 true (이 틱의 나머지 샘플링은 건너뛴다).
bool Function TryRecoverFromWeaponDrawn()
	if AutoWalkScript.DrawWeapon != 0 || !PlayerRef.IsWeaponDrawn()
		return false
	endif
	float now = Utility.GetCurrentRealTime()
	if now - fLastWeaponSheatheTime < fWeaponSheatheRetryInterval
		return false
	endif
	fLastWeaponSheatheTime = now
	Debug.Trace("AutoWalk: [MONITOR] " + _Stamp() + " Weapon drawn while walking. Forcing sheathe and resetting pathing.", 1)
	StopMonitoring()
	; AI 패키지가 걸려 있으면 sheathe idle이 무시될 수 있으므로 잠시 AI 제어를 푼다. (ResetPathing()이 다시 건다)
	Game.SetPlayerAIDriven(false)
	PlayerRef.EvaluatePackage(true)
	_ForceSheatheWeapon()
	ResetPathing(force1stPerson = false, withIdle = false)
	if AutoWalkScript.IsWalking()
		StartMonitoring()
	endif
	return true
EndFunction

; 로그 정렬용 공통 태그. t는 MonitorData.sampleTime과 같은 시계(Utility.GetCurrentRealTime)다.
; Papyrus 로그 헤더 시각은 초 단위라 같은 초 안의 샘플/감지/ResetPathing/마크 순서를 알 수 없어서 붙인다.
string Function _Stamp()
	return "t=" + Utility.GetCurrentRealTime() + " gen=" + iWalkGeneration
EndFunction

; 이 이벤트는 같은 스크립트 락을 OnTimer(지터 모니터)와 공유한다. 진동 지터 중에는 FootRight가 초당 수십 번
; 들어와 호출이 150개 넘게 대기열에 쌓이고(vibrate_in_elevator_corner.log의 스택 덤프), 그 사이 모니터 타이머가
; 수 초씩 밀려 샘플이 전부 버려졌다. 그래서 여기서는 네이티브 호출(Utility.GetCurrentRealTime 등) 없이
; 카운터만 올린다.
Event OnAnimationEvent(ObjectReference akSource, string asEventName)
	bool bIsAlternating = true
	if lastFootstep == asEventName
		bIsAlternating = false
		currentNotAlternatingCount += 1
	endif

	if asEventName == "FootLeft" || asEventName == "footLeft"
		currentSampleLeftFootsteps += 1
	elseif asEventName == "FootRight" || asEventName == "footRight"
		currentSampleRightFootsteps += 1
	endif

	totalFootstepCount += 1
	lastFootstep = asEventName

	; Debug.Trace("AutoWalk: [FOOTSTEP] Event=" + asEventName + \
	; 			" | Alternating=" + bIsAlternating + \
	; 			" | LeftSteps=" + currentSampleLeftFootsteps + \
	; 			" | RightSteps=" + currentSampleRightFootsteps + \
	; 			" | NotAlternatingCount=" + currentNotAlternatingCount, 1)
EndEvent

int EXECUTE_SAMPLE_RESULT_CONTINUE = -1 const
int EXECUTE_SAMPLE_RESULT_JITTER_DETECTED = 1 const
int EXECUTE_SAMPLE_RESULT_WALK_SPEED_CHANGED = 2 const
int EXECUTE_SAMPLE_RESULT_FOOTSTEP_CHECKS_COMPLETE = 4 const
int EXECUTE_SAMPLE_RESULT_FOOTSTEP_CHECK_ABORTED = 5 const

; ------------------------------------------------------------------------------
; 디버그: 사용자가 화면에서 지터("Crazy Dance")를 시각적으로 인지한 순간 MCM 핫키로 호출됨.
; ExecuteSample()이 매 틱 찍는 [JITTER] 요약 라인은 이동평균이라 어느 순간에 뭐가 어긋났는지
; 알기 어렵고, 반응 지연 때문에 "지금 이 순간"만 찍어봐야 진짜 원인 프레임은 이미 지나가 있는
; 경우가 많다. 그래서 여기서는 현재 sampleHistory 링버퍼(최근 iSampleHistorySize개 원시 샘플)를
; 오래된 것부터 순서대로 통째로 덤프해서, 나중에 로그만 보고도 그 순간의 개별 발자국/애니속도
; 변화를 재구성할 수 있게 한다.
; NOTE: 이 함수는 이 스크립트의 락을 기다리므로 발자국 이벤트 폭주 중에는 크게 늦게 실행될 수 있다.
;       사용자가 실제로 키를 누른 시각은 AutoWalk.OnControlDown()의 [JITTER-MARK-KEY] 로그를 기준으로 삼는다.
;       매 틱 [SAMPLE] 로그가 남으므로, 아래 덤프는 그 로그를 못 쓸 때를 위한 보조 자료다.
function MarkJitterObserved()
	Debug.Notification("AutoWalk: Jitter mark recorded.")
	Debug.Trace("AutoWalk: [JITTER-MARK] " + _Stamp() + " ===== User-observed jitter ===== WalkSpeed=" + AutoWalkScript.WalkSpeed + \
				", IsSneaking=" + PlayerRef.IsSneaking() + ", IsRunning=" + PlayerRef.IsRunning() + \
				", bOverEncumbered=" + bOverEncumbered + ", iFootstepCheckPhase=" + iFootstepCheckPhase + \
				", validSampleCount=" + validSampleCount, 1)

	if validSampleCount == 0
		Debug.Trace("AutoWalk: [JITTER-MARK] No samples collected yet, nothing to dump.", 1)
		return
	endIf

	; Ring buffer를 오래된 샘플 -> 최신 샘플 순서로 정렬해서 출력한다.
	int count = validSampleCount
	int oldestIndex = (sampleHistoryIndex - count + iSampleHistorySize) % iSampleHistorySize
	int i = 0
	while i < count
		int idx = (oldestIndex + i) % iSampleHistorySize
		MonitorData s = sampleHistory[idx]
		Debug.Trace("AutoWalk: [JITTER-MARK] #" + i + \
					" t=" + s.sampleTime + \
					" distance=" + s.distance + \
					" speed=" + s.speed + \
					" yawDelta=" + s.yawDelta + \
					" animSpeed=" + s.animSpeed + \
					" footL=" + s.footstepsLeft + \
					" footR=" + s.footstepsRight + \
					" limpCount=" + s.limpCount + \
					" runModeMismatch=" + s.runModeMismatch, 1)
		i += 1
	endWhile
endFunction

; return 0: continue monitoring, 1: jitter detected, 2: restart monitoring (WalkSpeed changed), 3: footstep checks complete, restore WalkSpeed
MonitorResult Function ExecuteSample(int walkSpeed, bool bIsSneaking, bool bIsRunning)
	MonitorResult result = new MonitorResult
	result.resultCode = EXECUTE_SAMPLE_RESULT_CONTINUE
	result.newWalkSpeed = walkSpeed

	; 물속(수영)에서는 발자국 이벤트가 발생하지 않으므로 발자국 검사/지터 판정을 건너뛴다.
	; 상태 전환 시 샘플 히스토리를 비워 물 밖으로 나온 직후 이전(물속) 샘플 때문에 오판정하지 않도록 한다.
	; TODO: 물속 테스트
	;TODO: 메뉴모드에서도 체크 재시작
	if SUP_F4SE.ActorIsSwimming(PlayerRef)
		if !bLastSampleSwimming
			Debug.Trace("AutoWalk: [MONITOR] Player swimming, skipping footstep checks.", 1)
			bLastSampleSwimming = true
			ResetPositionHistory()
			ResetFootstepCounters()
			validSampleCount = 0
			sampleHistoryIndex = 0
		endif
		return result
	else
		if bLastSampleSwimming
			Debug.Trace("AutoWalk: [MONITOR] Player left water, resuming footstep checks.", 1)
			bLastSampleSwimming = false
			ResetPositionHistory()
			ResetFootstepCounters()
			validSampleCount = 0
			sampleHistoryIndex = 0
		endif
	endif

	; 과적 상태에서는 WalkSpeed 0이 강제되므로, WalkSpeed 0을 기준으로 샘플 수집/지터 판정/발자국 진단을
	; 계속 진행한다. 과적 이동은 일반 걷기와 발자국 rate가 다를 수 있지만 강제된 WalkSpeed 0을 기준으로
	; 삼으면 동일한 기준이므로, _ProcessFootstepCheck()가 1/2/3 속도로 진행하지 못하게만 막으면 된다.
	if bOverEncumbered
		walkSpeed = 0
	endif

	if iLastCheckedWalkSpeed != walkSpeed
		ResetPositionHistory()
		ResetFootstepCounters()
		validSampleCount = 0
		sampleHistoryIndex = 0
		iLastCheckedWalkSpeed = walkSpeed
	endif

	if bGatePassInProgress
		; AutoWalk가 걷기를 멈추고 게이트를 넘기는 중이다. 서 있는 것을 막힌 것으로 보고 ResetPathing을 걸면 안 된다.
		if Utility.GetCurrentRealTime() - fGatePassStartTime < fGatePassMaxTime
			return result
		endif
		Debug.Trace("AutoWalk: [DOOR] Gate pass did not report back in " + fGatePassMaxTime + "s. Resuming sampling.", 1)
		bGatePassInProgress = false
		ResetPositionHistory()
		ResetFootstepCounters()
	endif

	sTickStamp = _Stamp()
	MonitorData currentSample = CollectSample()
	; Load Door로 다가가는 중이면 1인칭으로 바꾸고, 문 근처에 있는 동안은 3인칭 복귀를 미룬다.
	_UpdateLoadDoorProximity()
	if PendingAutoDoor != None
		_PassAutoloadDoor()
		return result
	endif
	if bDoorStallDetected
		; 문 앞에서 서 버렸다. 지터 감지와 같은 복구(1인칭 + ResetPathing, 재시도 횟수 관리)를 바로 태운다.
		bDoorStallDetected = false
		result.resultCode = EXECUTE_SAMPLE_RESULT_JITTER_DETECTED
		return result
	endif
	if currentSample != None
		; 매 틱 원시 샘플 1줄. [JITTER] 라인은 이동평균이라 원래 값을 되살릴 수 없어서, 조기/단일 샘플 판정 규칙을
		; 정상 주행 데이터로 검증하려면 이 로그가 필요하다. 이동평균은 분석 시 이 값들로 다시 계산할 수 있다.
		Debug.Trace("AutoWalk: [SAMPLE] t=" + currentSample.sampleTime + " gen=" + iWalkGeneration + \
					" dt=" + fLastSampleDeltaTime + \
					" dist=" + currentSample.distance + \
					" dZ=" + fLastSampleDeltaZ + \
					" yaw=" + currentSample.yawDelta + \
					" anim=" + currentSample.animSpeed + \
					" L=" + currentSample.footstepsLeft + \
					" R=" + currentSample.footstepsRight + \
					" limp=" + currentSample.limpCount + \
					" run=" + bIsRunning + \
					" ws=" + walkSpeed + \
					" sneak=" + bIsSneaking + \
					" phase=" + iFootstepCheckPhase, 1)
	endif
	; 1인칭 전환 뒤 3인칭 복귀 대기 중이면, 정상 속도로 움직이는 샘플이 연속으로 나왔을 때 복귀한다.
	if bRestore3rdPending && currentSample != None && !bNearLoadDoor
		if fLastSampleDeltaTime < fMinSampleTimeForSpeed
			; 너무 짧은 샘플은 속도를 믿을 수 없으므로 세지도 지우지도 않는다.
		elseif currentSample.speed >= _GetRestore3rdExpectedSpeed(walkSpeed, bIsSneaking) * fRestore3rdSpeedRatio
			iRestore3rdGoodCount += 1
		else
			iRestore3rdGoodCount = 0
		endif
		if !_IsIdleSample(currentSample)
			fRestore3rdActiveTime += fLastSampleDeltaTime
		endif
		if iRestore3rdGoodCount >= iRestore3rdGoodSamples
			_Restore3rdPersonNow("moving")
		elseif fRestore3rdActiveTime >= fRestore3rdMaxWait
			_Restore3rdPersonNow("timeout")
		endif
	endif

	; ResetPathing() 직후 유예 구간인지. (세이브에 남은 값이 현재 실시간보다 클 수 있으므로 음수는 제외한다.)
	float sinceReset = Utility.GetCurrentRealTime() - fLastPathingResetTime
	bool bInResetGrace = sinceReset >= 0.0 && sinceReset < fPostResetGraceTime
	if bInResetGrace && bFootstepBurstDetected
		Debug.Trace("AutoWalk: [MONITOR] " + sTickStamp + " Burst ignored: " + sinceReset + "s after ResetPathing.", 1)
		bFootstepBurstDetected = false
	endif
	; 발자국 폭주/같은 발 연속은 이동평균 창을 기다리지 않고 즉시 판정한다.
	; 타이머 지연으로 샘플이 버려진 경우(currentSample == None)에도 CollectSample()이 판정해 두었으므로 먼저 확인한다.
	if bFootstepBurstDetected
		bFootstepBurstDetected = false
		if bIsSneaking == false
			Debug.Notification("AutoWalk: DEBUG: Jittering detected!: footstep burst")
			result.resultCode = EXECUTE_SAMPLE_RESULT_JITTER_DETECTED
			return result
		endif
	endif
	if currentSample == None
		return result
	endif

	; 제자리에 완전히 서 있는 샘플(이동/애니메이션/발자국 없음)은 이동평균 창에 넣지 않는다.
	; 출발/재출발/ResetPathing 직후에는 그리드 DB 검색과 엔진의 경로 탐색 때문에 4~12초쯤 서 있다가 걷기 시작하는 일이 흔하다.
	; 이 샘플이 창에 들어가면 발자국 비율이 0이거나 낮게 나와 "zero/insufficient footstep events"로 오탐하고,
	; 그 ResetPathing이 경로 탐색을 다시 시작시켜 또 서 있게 되는 악순환이 생긴다.
	; (R1 테스트 로그 09:57:40~09:57:59: 서 있는 동안 ResetPathing 3회 연속, 1인칭 강제 전환)
	; 다만 fIdleStuckTimeout 넘게 계속 서 있으면 실제로 막힌 것으로 보고 지터로 보고해 ResetPathing을 시도하게 한다.
	; 제자리 회전(yaw)은 따지지 않는다: 새 경로 쪽으로 몸을 돌리는 정상 동작이고, 회전 댄스는 발자국 이벤트가 쏟아지므로 여기에 해당하지 않는다.
	if _IsIdleSample(currentSample)
		float sinceHold = Utility.GetCurrentRealTime() - fIdleHoldStartTime
		if sinceHold >= 0.0 && sinceHold < fIdleHoldDuration
			; 새 목적지 계산을 기다리며 서 있는 중이다. 막힌 것이 아니므로 시간을 쌓지 않는다.
			fIdleAccumTime = 0.0
			fPendingGapTime += fLastSampleDeltaTime
			return result
		endif
		fIdleAccumTime += fLastSampleDeltaTime
		float idleTimeout = fIdleStuckTimeout
		if iMovesSinceRestart >= iIdleMidWalkMinMoves
			idleTimeout = fIdleStuckTimeoutMidWalk
		endif
		; 창에 넣지 않는 시간은 걸은 시간이 아니므로 버려진 샘플과 같이 공백으로 기록해 창 시간에서 뺀다.
		; 빼지 않으면 걷다가 멈춘 경우 창 시간만 늘어나 발자국 비율이 희석되고, 14초를 기다리지 않고
		; "insufficient footstep events"로 판정된다. (R7 테스트 로그 10:59:53: 7초 서 있었는데 감지)
		fPendingGapTime += fLastSampleDeltaTime
		if fIdleAccumTime < idleTimeout
			return result
		endif
		Debug.Trace("AutoWalk: [JITTER] " + sTickStamp + " Detected potential jittering: standing still for " + fIdleAccumTime + "s. (limit=" + idleTimeout + ", movesBefore=" + iMovesSinceRestart + ")", 1)
		fIdleAccumTime = 0.0
		if bIsSneaking == false
			result.resultCode = EXECUTE_SAMPLE_RESULT_JITTER_DETECTED
		endif
		return result
	endif
	fIdleAccumTime = 0.0
	if currentSample.speed > fIdleMidWalkMoveSpeed && fLastSampleDeltaTime >= fMinSampleTimeForSpeed
		iMovesSinceRestart += 1
	endif

	if bInResetGrace
		; 리셋 직후 방향을 잡는 구간의 샘플은 창에 넣지 않고 공백으로 기록한다.
		fPendingGapTime += fLastSampleDeltaTime
		iSlideSampleCount = 0
		return result
	endif

	; 미끄러짐 조기 판정. 발자국 이벤트가 나오는 애니메이션으로 확인됐거나 진단 중일 때만 본다
	; (발자국 이벤트가 없는 애니메이션은 항상 0이므로 제외. 아래 창 기반 "zero footstep" 규칙과 같은 조건).
	if fLastSampleDeltaTime < fMinSampleTimeForSpeed
		; 너무 짧은 샘플은 판단하지 않는다.
	elseif currentSample.speed > fSlideMinSpeed && currentSample.footstepsLeft + currentSample.footstepsRight == 0
		iSlideSampleCount += 1
	else
		iSlideSampleCount = 0
	endif
	if iSlideSampleCount >= iSlideSampleLimit
		iSlideSampleCount = 0
		if bIsSneaking == false && walkSpeed >= 0 && walkSpeed <= 3 && (iFootstepCheckPhase > 0 || IsFootstepSupported(walkSpeed))
			Debug.Trace("AutoWalk: [JITTER] " + sTickStamp + " Detected potential jittering: sliding (moving without footsteps) for " + iSlideSampleLimit + " samples. speed=" + currentSample.speed + ", anim=" + currentSample.animSpeed, 1)
			Debug.Notification("AutoWalk: DEBUG: Jittering detected!: sliding")
			result.resultCode = EXECUTE_SAMPLE_RESULT_JITTER_DETECTED
			return result
		endif
	endif

	; 히스토리 배열에 샘플 저장 (Ring Buffer)
	int currentSampleIndex = sampleHistoryIndex
	; 좌우 발자국 수가 균형인데(차이 1 이하, 양쪽 다 있음) 같은 발 연속이 1~2회 찍힌 샘플은 실제 절뚝임이 아니라
	; 발자국 이벤트 두 개의 처리 순서가 뒤바뀐 것이다(좌우좌우가 좌좌우우로 도착). 정상 달리기에서도 나오며,
	; 창 평균에 넣으면 "excessive non-alternating footsteps"로 오탐한다.
	; (2026-12-06 로그 03:05:48, 04:18:11: 초당 300 안팎으로 달리던 중 AvgLimpCount=0.33, 좌우 합 13/14, 20/21)
	; 전체 로그 집계: 초당 150 넘게 이동 중인 limp=2 샘플 24개는 전부 좌우 차이 1 이하였고,
	; 실제 이상 동작(회전 댄스 등)은 limp와 좌우 차이가 함께 3 이상이었다. [SAMPLE] 로그에는 원래 값이 남는다.
	int limpLRDiff = currentSample.footstepsLeft - currentSample.footstepsRight
	if limpLRDiff < 0
		limpLRDiff = -limpLRDiff
	endif
	if currentSample.limpCount > 0 && currentSample.limpCount <= 2 && limpLRDiff <= 1 && currentSample.footstepsLeft > 0 && currentSample.footstepsRight > 0
		currentSample.limpCount = 0
	endif
	sampleHistory[sampleHistoryIndex] = currentSample
	if sampleGapBefore == None || sampleGapBefore.Length != iSampleHistorySize
		sampleGapBefore = new float[iSampleHistorySize] ; 이 변수가 없던 세이브
	endif
	sampleGapBefore[sampleHistoryIndex] = fPendingGapTime
	fPendingGapTime = 0.0
	sampleHistoryIndex = (sampleHistoryIndex + 1) % iSampleHistorySize
	if validSampleCount < iSampleHistorySize
		validSampleCount += 1
	endif

	; 이동평균 계산 (Moving Average)
	float sumAnimSpeed = 0.0
	float sumSpeed = 0.0
	float sumDistance = 0.0
	float sumYawDelta = 0.0
	int sumLeftFootsteps = 0
	int sumRightFootsteps = 0
	int sumLimpCount = 0
	float sumRunModeMismatch = 0.0

	int i = 0
	while i < validSampleCount
		sumAnimSpeed += sampleHistory[i].animSpeed
		sumSpeed += sampleHistory[i].speed
		sumDistance += sampleHistory[i].distance
		sumYawDelta += sampleHistory[i].yawDelta
		sumLeftFootsteps += sampleHistory[i].footstepsLeft
		sumRightFootsteps += sampleHistory[i].footstepsRight
		sumLimpCount += sampleHistory[i].limpCount
		sumRunModeMismatch += sampleHistory[i].runModeMismatch as float
		i += 1
	endWhile

	float avgAnimSpeed = sumAnimSpeed / validSampleCount
	float avgRunModeMismatch = sumRunModeMismatch / validSampleCount
	float avgLimpCount = sumLimpCount as float / validSampleCount

	if validSampleCount < iSampleHistorySize
		;Debug.Trace("AutoWalk: [MONITOR] Not enough samples for moving average. Current count: " + validSampleCount + ", required: " + iSampleHistorySize, 1)
		; 출발 직후/ResetPathing 직후에는 창이 차기까지 약 8초가 걸리는데, 회전 댄스는 출발 몇 초 안에 시작된다.
		; (dancing_rotating.log: 사용자가 지터를 표시한 시점에 샘플 4개) 그래서 정상 출발에서는 나오지 않는
		; 같은 발 연속만 조기 판정한다. 회전/이동 거리/RunModeMismatch는 출발 직후 정렬·가속 구간과 구분이 안 되므로 쓰지 않는다.
		if validSampleCount >= iEarlyCheckMinSamples && bIsSneaking == false && avgLimpCount > fEarlyLimpThreshold
			Debug.Trace("AutoWalk: [JITTER] " + sTickStamp + " Detected potential jittering early due to excessive non-alternating footsteps. samples=" + validSampleCount + \
						", AvgLimpCount=" + avgLimpCount + ", sumLeftFootsteps=" + sumLeftFootsteps + ", sumRightFootsteps=" + sumRightFootsteps, 1)
			result.resultCode = EXECUTE_SAMPLE_RESULT_JITTER_DETECTED
			return result
		endif
		return result
	endif

	; 초당 평균 발자국 이벤트 수
	int newestIndex = (sampleHistoryIndex - 1 + iSampleHistorySize) % iSampleHistorySize
	int oldestIndex = (sampleHistoryIndex - validSampleCount + iSampleHistorySize) % iSampleHistorySize

	float newestTime = sampleHistory[newestIndex].sampleTime
	float oldestTime = sampleHistory[oldestIndex].sampleTime
	float totalWindowTime = newestTime - oldestTime
	; 창 안에서 버려진 구간(지도/메뉴로 멈춘 시간 등)은 걸은 시간이 아니므로 뺀다.
	; 빼지 않으면 그 시간만큼 발자국 비율과 DistancePerSec가 희석되어 "insufficient footstep events"로 오탐한다.
	; (A5 테스트 로그: 7.2초 공백이 창에 포함되어 정상 보행인데 LeftRatePerSec=0.71)
	; 가장 오래된 샘플 앞의 공백은 창 밖이므로 제외한다.
	i = 0
	while i < validSampleCount
		if i != oldestIndex
			totalWindowTime -= sampleGapBefore[i]
		endif
		i += 1
	endWhile

	float leftRatePerSec = 0.0
	float rightRatePerSec = 0.0
	float distancePerSec = 0.0
	float yawDeltaPerSec = 0.0
	if totalWindowTime > 0.0
		leftRatePerSec = sumLeftFootsteps as float / totalWindowTime
		rightRatePerSec = sumRightFootsteps as float / totalWindowTime
		distancePerSec = sumDistance / totalWindowTime
		yawDeltaPerSec = sumYawDelta / totalWindowTime
		; Use total traveled distance over the whole window rather than summing per-sample speeds again.
	endif

	Debug.Trace("AutoWalk: [JITTER] " + sTickStamp + " samples=" + validSampleCount + \
				" | AvgAnimSpeed=" + avgAnimSpeed + \
				" | YawDeltaPerSec=" + yawDeltaPerSec + \
				" | DistancePerSec=" + distancePerSec + \
				" | AvgRunModeMismatch=" + avgRunModeMismatch + \
				" | AvgLimpCount=" + avgLimpCount + \
				" | LeftRatePerSec=" + leftRatePerSec + \
				" | RightRatePerSec=" + rightRatePerSec + \
				" | IsRunning=" + bIsRunning + \
				" | WalkSpeed=" + walkSpeed, 1)

	float minExpectedFootstepRate = 0.0
	bool bIsSupportedAnim = false
	; 0=walk, 1=fast walk, 2=jog, 3=run
	if bIsSneaking == false
		if walkSpeed >= 0 && walkSpeed <= 3
			bIsSupportedAnim = IsFootstepSupported(walkSpeed)
			minExpectedFootstepRate = GetExpectedFootstepRate(walkSpeed)
		endif
	endif

	; WalkSpeed 0~3 모두 발자국 이벤트 체크
	if bIsSupportedAnim
		if rightRatePerSec == 0.0 || leftRatePerSec == 0.0
			Debug.Trace("AutoWalk: [JITTER] " + sTickStamp + " Detected potential jittering due to zero footstep events. LeftRatePerSec=" + \
			 			leftRatePerSec + ", RightRatePerSec=" + rightRatePerSec + \
						", sumLeftFootsteps=" + sumLeftFootsteps + ", sumRightFootsteps=" + sumRightFootsteps, 1)
			result.resultCode = EXECUTE_SAMPLE_RESULT_JITTER_DETECTED
			return result
		endif

		if avgLimpCount > 0.3
			Debug.Trace("AutoWalk: [JITTER] " + sTickStamp + " Detected potential jittering due to excessive non-alternating footsteps. AvgLimpCount=" + avgLimpCount + \
						", sumLeftFootsteps=" + sumLeftFootsteps + ", sumRightFootsteps=" + sumRightFootsteps, 1)
			result.resultCode = EXECUTE_SAMPLE_RESULT_JITTER_DETECTED
			return result
		endif

		if (leftRatePerSec < minExpectedFootstepRate || rightRatePerSec < minExpectedFootstepRate)
			Debug.Trace("AutoWalk: [JITTER] " + sTickStamp + " Detected potential jittering due to insufficient footstep events. LeftRatePerSec=" + \
			 			leftRatePerSec + ", RightRatePerSec=" + rightRatePerSec + \
						", sumLeftFootsteps=" + sumLeftFootsteps + ", sumRightFootsteps=" + sumRightFootsteps, 1)
			result.resultCode = EXECUTE_SAMPLE_RESULT_JITTER_DETECTED
			return result
		endif

		float ratio = 0.0
		if leftRatePerSec > rightRatePerSec
			if leftRatePerSec > 0.0
				ratio = rightRatePerSec / leftRatePerSec
			endif
		else
			if rightRatePerSec > 0.0
				ratio = leftRatePerSec / rightRatePerSec
			endif
		endif

		if ratio < 0.4 && (leftRatePerSec > 0.0 || rightRatePerSec > 0.0)
			Debug.Trace("AutoWalk: [JITTER] " + sTickStamp + " Detected potential jittering due to uneven footstep events. LeftRatePerSec=" + \
						 leftRatePerSec + ", RightRatePerSec=" + rightRatePerSec + ", ratio=" + ratio, 1)
			result.resultCode = EXECUTE_SAMPLE_RESULT_JITTER_DETECTED
			return result
		endif
	else
		if iFootstepCheckPhase > 0
			; 지원여부를 알기 전인 진단 단계부터 footstep이 0이 나온다면 일단 ResetPathing을 해본다.
			if rightRatePerSec == 0.0 || leftRatePerSec == 0.0
				Debug.Trace("AutoWalk: [JITTER] " + sTickStamp + " Detected potential jittering while checking footstep capabilities. LeftRatePerSec=" + \
							leftRatePerSec + ", RightRatePerSec=" + rightRatePerSec + \
							", sumLeftFootsteps=" + sumLeftFootsteps + ", sumRightFootsteps=" + sumRightFootsteps, 1)
				result.resultCode = EXECUTE_SAMPLE_RESULT_JITTER_DETECTED
				return result
			endif
			if avgLimpCount > 0.25
				Debug.Trace("AutoWalk: [JITTER] " + sTickStamp + " Detected potential jittering while checking footstep capabilities due to excessive non-alternating footsteps. AvgLimpCount=" + avgLimpCount + \
							", sumLeftFootsteps=" + sumLeftFootsteps + ", sumRightFootsteps=" + sumRightFootsteps, 1)
				result.resultCode = EXECUTE_SAMPLE_RESULT_JITTER_DETECTED
				return result
			endif
		endif
	endif

	int jitterCase = 0
	float absoluteAnimSpeed = Math.Abs(avgAnimSpeed)
	if absoluteAnimSpeed > 0.0
		float walkSpeedRatio = distancePerSec / absoluteAnimSpeed
		if walkSpeedRatio < 0.3
			jitterCase = 1
		elseif walkSpeedRatio > 2.0
			jitterCase = 2
		endif
	else
		; avgAnimSpeed == 0 (걷기 애니메이션이 전혀 재생되지 않음): distancePerSec/absoluteAnimSpeed
		; 비율을 계산할 수 없어 기존 로직에서는 이 경우가 통째로 무시됐다. 그런데 애니속도가 0인데
		; 실제로도 거의 이동하지 않는다면(제자리에 멈춰 섬) 걷기가 진행되지 않는 지터 상태다.
		; 이 경우를 명시적으로 감지한다. (fJitterDistanceThreshold는 "초당 이동 거리" 임계값으로,
		; 위 비율 방식이 다루지 못하는 이 케이스를 위해 존재한다. TODO: 데이터 수집 후 튜닝)
		if distancePerSec < fJitterDistanceThreshold
			jitterCase = 3
		endif
	endif

	; 아래 두 케이스는 발자국 이벤트 지원 여부와 무관하게 판정한다.
	float expectedDistancePerSec = GetExpectedDistancePerSec(walkSpeed)

	; case 4: 걷기-뛰기 반복 / 절뚝임. Run 모드(WalkSpeed 3)인데 IsRunning이 거의 계속 False이고 달리기 속도의
	; 절반도 못 낸다. 애니속도와 실제 이동 거리의 비율은 정상(0.7 안팎)이라 case 1/2로는 잡히지 않는다.
	; (walk_run_loop*.log, diamond_city-uss_rip_tide.log, dancing_rotating.log)
	if jitterCase == 0 && GetExpectedRunning(walkSpeed)
		if avgRunModeMismatch >= fRunModeMismatchThreshold && distancePerSec < expectedDistancePerSec * fRunModeMismatchMaxDistanceRatio
			jitterCase = 4
		endif
	endif

	; case 5: 제자리 회전 댄스. 계속 돌기만 하고 앞으로 나아가지 못한다. (crazy_dancing_rotating.log, dancing_rotating.log)
	if jitterCase == 0 && yawDeltaPerSec >= fJitterYawThreshold && distancePerSec < expectedDistancePerSec * fSpinMaxDistanceRatio
		jitterCase = 5
	endif

	if jitterCase > 0
		if bIsSneaking == false
			Debug.Trace("AutoWalk: [JITTER] " + sTickStamp + " Detected potential jittering. jitterCase=" + jitterCase + ", LeftRatePerSec=" + leftRatePerSec + ", RightRatePerSec=" + rightRatePerSec + ", DistancePerSec=" + distancePerSec + ", YawDeltaPerSec=" + yawDeltaPerSec + ", AvgLimpCount=" + avgLimpCount + ", AvgRunModeMismatch=" + avgRunModeMismatch, 1)
			Debug.Notification("AutoWalk: DEBUG: Jittering detected!: case " + jitterCase)
			result.resultCode = EXECUTE_SAMPLE_RESULT_JITTER_DETECTED
			return result
		else
			Debug.Trace("AutoWalk: [JITTER] " + sTickStamp + " Detected potential jittering, but player is sneaking. not supported yet. jitterCase=" + jitterCase + ", LeftRatePerSec=" + leftRatePerSec + ", RightRatePerSec=" + rightRatePerSec + ", DistancePerSec=" + distancePerSec + ", YawDeltaPerSec=" + yawDeltaPerSec, 1)
		endif
	endif

	; Footstep capability check
	int footstepResultCode = _ProcessFootstepCheck(walkSpeed, bIsSneaking, bIsRunning, distancePerSec, yawDeltaPerSec, leftRatePerSec, rightRatePerSec, currentSampleIndex)
	if footstepResultCode >= 0 && footstepResultCode <= 3
		result.resultCode = EXECUTE_SAMPLE_RESULT_WALK_SPEED_CHANGED
		result.newWalkSpeed = footstepResultCode
		return result
	elseif footstepResultCode == 4
		result.resultCode = EXECUTE_SAMPLE_RESULT_FOOTSTEP_CHECKS_COMPLETE
		return result
	elseif footstepResultCode == EXECUTE_SAMPLE_RESULT_FOOTSTEP_CHECK_ABORTED
		result.resultCode = EXECUTE_SAMPLE_RESULT_FOOTSTEP_CHECK_ABORTED
		return result
	endif

	return result
EndFunction

; ------------------------------------------------------------------------------
; Internal Functions
; ------------------------------------------------------------------------------

; Footstep check helpers for WalkSpeed 0~3
string Function GetFootstepAnimationName(int walkSpeed)
	if walkSpeed == 0
		return "WALK"
	elseif walkSpeed == 1
		return "FASTWALK"
	elseif walkSpeed == 2
		return "JOG"
	elseif walkSpeed == 3
		return "RUN"
	endif
	return "UNKNOWN"
EndFunction

float Function GetExpectedFootstepRate(int walkSpeed)
	if walkSpeed == 0
		return fExpectedWalkFootstepRate
	elseif walkSpeed == 1
		return fExpectedFastWalkFootstepRate
	elseif walkSpeed == 2
		return fExpectedJogFootstepRate
	elseif walkSpeed == 3
		return fExpectedRunFootstepRate
	endif
	return 0.0
EndFunction

; 3인칭 복귀 판정에 쓰는 기대 속도.
; 은신 중에는 WalkSpeed와 상관없이 걷기 수준(실측 약 110/s, WalkSpeed=2)으로만 움직이므로
; 걷기 기대 속도를 넘지 않게 한다. 그러지 않으면 '움직임 확인'이 안 돼 8초 timeout까지 1인칭으로 남는다.
float Function _GetRestore3rdExpectedSpeed(int walkSpeed, bool bIsSneaking)
	float expected = GetExpectedDistancePerSec(walkSpeed)
	if bIsSneaking && expected > fExpectedWalkDistancePerSec
		expected = fExpectedWalkDistancePerSec
	endif
	return expected
EndFunction

float Function GetExpectedDistancePerSec(int walkSpeed)
	if walkSpeed == 0
		return fExpectedWalkDistancePerSec
	elseif walkSpeed == 1
		return fExpectedFastWalkDistancePerSec
	elseif walkSpeed == 2
		return fExpectedJogDistancePerSec
	elseif walkSpeed == 3
		return fExpectedRunDistancePerSec
	endif
	return 0.0
EndFunction

; TODO: 실측데이터 수집
float Function GetFootstepCheckMinDistance(int walkSpeed)
	if walkSpeed == 0
		return 20.0
	elseif walkSpeed == 1
		return 40.0
	elseif walkSpeed == 2
		return 60.0
	elseif walkSpeed == 3
		return 80.0
	endif
	return 0.0
EndFunction

bool Function GetExpectedRunning(int walkSpeed, bool forInputLayer = false)
	;함정: fast walk, jogg가 가능하기 위해서는 InputEnableLayer.EnableRunning(true)로 설정되어 있어야 한다.
	;     그렇지만 PlayerRef.IsRunning()는 false로 나온다.
	if walkSpeed == 0
		return false
	elseif walkSpeed == 1
		if forInputLayer
			return true
		else
			return false
		endif
	elseif walkSpeed == 2
		if forInputLayer
			return true
		else
			return false
		endif
	elseif walkSpeed == 3
		return true
	endif
	return false
EndFunction

bool Function IsFootstepCheckDone(int walkSpeed)
	if walkSpeed == 0
		return bWalkFootstepChecked
	elseif walkSpeed == 1
		return bFastWalkFootstepChecked
	elseif walkSpeed == 2
		return bJogFootstepChecked
	elseif walkSpeed == 3
		return bRunFootstepChecked
	endif
	return false
EndFunction

bool Function IsFootstepSupported(int walkSpeed)
	if walkSpeed == 0
		return bWalkFootstepSupported
	elseif walkSpeed == 1
		return bFastWalkFootstepSupported
	elseif walkSpeed == 2
		return bJogFootstepSupported
	elseif walkSpeed == 3
		return bRunFootstepSupported
	endif
	return false
EndFunction

int Function FindNextUncheckedFootstepSpeed(int startIndex)
	int i = startIndex
	while i < 4
		if !IsFootstepCheckDone(i)
			return i
		endif
		i += 1
	endWhile
	return -1
EndFunction

Function SaveFootstepCheckResult(int walkSpeed)
	string resultStr = "Unknown"
	if walkSpeed == 0
		SUP_F4SE.ModLocalDataSetInt("Mors:AutoWalk", "bWalkFootstepChecked", bWalkFootstepChecked as int)
		SUP_F4SE.ModLocalDataSetInt("Mors:AutoWalk", "bWalkFootstepSupported", bWalkFootstepSupported as int)
	elseif walkSpeed == 1
		SUP_F4SE.ModLocalDataSetInt("Mors:AutoWalk", "bFastWalkFootstepChecked", bFastWalkFootstepChecked as int)
		SUP_F4SE.ModLocalDataSetInt("Mors:AutoWalk", "bFastWalkFootstepSupported", bFastWalkFootstepSupported as int)
	elseif walkSpeed == 2
		SUP_F4SE.ModLocalDataSetInt("Mors:AutoWalk", "bJogFootstepChecked", bJogFootstepChecked as int)
		SUP_F4SE.ModLocalDataSetInt("Mors:AutoWalk", "bJogFootstepSupported", bJogFootstepSupported as int)
	elseif walkSpeed == 3
		SUP_F4SE.ModLocalDataSetInt("Mors:AutoWalk", "bRunFootstepChecked", bRunFootstepChecked as int)
		SUP_F4SE.ModLocalDataSetInt("Mors:AutoWalk", "bRunFootstepSupported", bRunFootstepSupported as int)
	endif
EndFunction

Function ResetFootstepCheckResults()
	bWalkFootstepChecked = false
	bFastWalkFootstepChecked = false
	bJogFootstepChecked = false
	bRunFootstepChecked = false
	bWalkFootstepSupported = false
	bFastWalkFootstepSupported = false
	bJogFootstepSupported = false
	bRunFootstepSupported = false
EndFunction

bool Function AreAllFootstepChecksDone()
	return bWalkFootstepChecked && bFastWalkFootstepChecked && bJogFootstepChecked && bRunFootstepChecked
EndFunction

; 제자리 정지 판정을 seconds초 동안 보류한다. 0을 주면 보류를 끝내고 정지 시간을 처음부터 다시 센다.
; 걷는 중 커스텀 마커를 바꾸면 새 목적지 계산(그리드 검색 9~10초 + 지면 높이 측정 약 4초)이 끝날 때까지
; 캐릭터가 서서 기다리는데, 이것이 14초를 넘겨 "standing still"로 오탐했다. (E1 로그 02:13:21, 02:13:58)
; 계산 결과가 오지 않는 경우에도 seconds가 지나면 판정이 다시 살아난다.
Function HoldIdleCheck(float seconds)
	fIdleAccumTime = 0.0
	iMovesSinceRestart = 0 ; 목적지가 바뀌면 경로를 새로 잡으므로 출발 직후와 같은 기준(14초)을 쓴다
	fIdleHoldStartTime = Utility.GetCurrentRealTime()
	fIdleHoldDuration = seconds
EndFunction

Function ResetPositionHistory()
	lastPositionX = PlayerRef.GetPositionX()
	lastPositionY = PlayerRef.GetPositionY()
	lastPositionZ = PlayerRef.GetPositionZ()
	lastPositionYaw = PlayerRef.GetAngleZ()
	lastSampleTime = Utility.GetCurrentRealTime()
	sampleHistory = new MonitorData[iSampleHistorySize]
	sampleHistoryIndex = 0
	validSampleCount = 0
	sampleGapBefore = new float[iSampleHistorySize]
	fPendingGapTime = 0.0
	fIdleAccumTime = 0.0
	iSlideSampleCount = 0
	iMovesSinceRestart = 0
	Debug.Trace("AutoWalk: [MONITOR] Player Position History Reset.", 1)
EndFunction

Function ResetFootstepCounters()
	totalFootstepCount = 0
	lastFootstep = ""
	currentSampleLeftFootsteps = 0
	currentSampleRightFootsteps = 0
	currentNotAlternatingCount = 0
	bFootstepBurstDetected = false
	Debug.Trace("AutoWalk: [MONITOR] Footstep Counters Reset.", 1)
EndFunction

; 제자리에 서 있는 샘플인지(이동/애니메이션 없음. 제자리 회전은 허용).
; 서 있는 동안에도 발자국 이벤트가 가끔 하나씩 온다(R1/R7 로그: dist=0, anim=0인데 L=1). 이것을 "움직임"으로 보면
; 정지 시간 누적이 계속 0으로 돌아가므로 한 샘플에 1개까지는 정지로 본다. 회전 댄스는 한쪽 발이 샘플당 3회 이상이다.
bool Function _IsIdleSample(MonitorData s)
	return s.distance < 1.0 && Math.Abs(s.animSpeed) < 1.0 && (s.footstepsLeft + s.footstepsRight) <= 1
EndFunction

float Function _GetAngularDistance(float currentYaw, float lastYaw)
	float diff = currentYaw - lastYaw

	while diff > 180.0
		diff -= 360.0
	endWhile
	while diff < -180.0
		diff += 360.0
	endWhile

	return Math.Abs(diff)
EndFunction

MonitorData Function CollectSample()
	float currentTime = Utility.GetCurrentRealTime()
	float deltaTime = currentTime - lastSampleTime

	if deltaTime <= 0.0
		Debug.Trace("AutoWalk: [MONITOR] Time difference is zero or negative. deltaTime=" + deltaTime + ", lastSampleTime=" + lastSampleTime + ", currentTime=" + currentTime, 1)
		return None
	endif

	float currentX = PlayerRef.GetPositionX()
	float currentY = PlayerRef.GetPositionY()
	float currentZ = PlayerRef.GetPositionZ()
	float currentYaw = PlayerRef.GetAngleZ()

	if deltaTime > fMaxSampleDeltaTime
		float gapDX = currentX - lastPositionX
		float gapDY = currentY - lastPositionY
		Debug.Trace("AutoWalk: [MONITOR] " + sTickStamp + " Abnormal deltaTime detected: " + deltaTime + "s, discarding sample. dist=" + Math.sqrt(gapDX*gapDX + gapDY*gapDY) + \
					", L=" + currentSampleLeftFootsteps + ", R=" + currentSampleRightFootsteps + ", limp=" + currentNotAlternatingCount, 1)
		; 진동 지터의 발자국 이벤트 폭주가 타이머를 밀어낸 경우일 수 있으므로 버리기 전에 폭주 여부만 확인한다.
		; 구간이 길어 같은 발 연속 횟수는 정상 보행에서도 쌓일 수 있으니 초당 발자국 수만 본다.
		_CheckFootstepBurst(deltaTime, false)
		fPendingGapTime += deltaTime
		lastPositionX = currentX
		lastPositionY = currentY
		lastPositionZ = currentZ
		lastPositionYaw = currentYaw
		lastSampleTime = currentTime
		currentSampleLeftFootsteps = 0
		currentSampleRightFootsteps = 0
		currentNotAlternatingCount = 0
		return None
	endif

	MonitorData sample = new MonitorData

	float deltaX = currentX - lastPositionX
	float deltaY = currentY - lastPositionY
	float deltaZ = currentZ - lastPositionZ
	float actualDistance = Math.sqrt(deltaX*deltaX + deltaY*deltaY)
	float actualSpeed = actualDistance / deltaTime
	if actualSpeed > fTeleportSpeedThreshold
		; 걸어서는 나올 수 없는 속도 = 순간이동(문/게이트 통과로 월드스페이스나 셀이 바뀜).
		; 이 샘플이 창에 들어가면 DistancePerSec가 수천으로 튀어 jitterCase=2로 오탐한다.
		; (R6 테스트 로그: Diamond City 게이트를 나가는 순간 dist=29892, 8초 뒤 jitterCase=2 → 1인칭 강제 전환)
		; 타이머 지연 샘플과 같은 방식으로 버린다.
		Debug.Trace("AutoWalk: [MONITOR] " + sTickStamp + " Teleport detected: dist=" + actualDistance + " in " + deltaTime + "s, discarding sample.", 1)
		fPendingGapTime += deltaTime
		lastPositionX = currentX
		lastPositionY = currentY
		lastPositionZ = currentZ
		lastPositionYaw = currentYaw
		lastSampleTime = currentTime
		currentSampleLeftFootsteps = 0
		currentSampleRightFootsteps = 0
		currentNotAlternatingCount = 0
		return None
	endif
	fLastSampleDeltaTime = deltaTime
	fLastSampleDeltaZ = deltaZ

	float yawDelta = _GetAngularDistance(currentYaw, lastPositionYaw)
	float animSpeed = PlayerRef.GetAnimationVariableFloat("Speed")

	sample.distance = actualDistance
	sample.animSpeed = animSpeed
	sample.speed = actualSpeed
	sample.yawDelta = yawDelta
	sample.footstepsLeft = currentSampleLeftFootsteps
	sample.footstepsRight = currentSampleRightFootsteps
	sample.limpCount = currentNotAlternatingCount
	sample.runModeMismatch = PlayerRef.IsRunning() != GetExpectedRunning(AutoWalkScript.WalkSpeed)
	sample.sampleTime = currentTime

	;Debug.Trace("AutoWalk: [MONITOR] Sample Collected: distance=" + actualDistance + ", speed=" + actualSpeed + ", yawDelta=" + yawDelta + ", animSpeed=" + animSpeed + ", footstepsLeft=" + currentSampleLeftFootsteps + ", footstepsRight=" + currentSampleRightFootsteps + ", runModeMismatch=" + sample.runModeMismatch + ", limpCount=" + sample.limpCount, 1)
	_CheckFootstepBurst(deltaTime, true)
	currentSampleLeftFootsteps = 0
	currentSampleRightFootsteps = 0
	currentNotAlternatingCount = 0

	lastPositionX = currentX
	lastPositionY = currentY
	lastPositionZ = currentZ
	lastPositionYaw = currentYaw
	lastSampleTime = currentTime

	return sample
EndFunction

; 이번 샘플 구간에 쌓인 발자국 카운터로 발자국 폭주/같은 발 연속을 즉시 판정해 bFootstepBurstDetected에 기록한다.
; 회전 댄스(한쪽 발만 샘플당 3~19회)와 진동(샘플당 14회)은 이동평균 창(약 8초)이 차기 전에 잡을 수 있다.
; 발자국 이벤트를 지원하지 않는 애니메이션은 이벤트가 아예 오지 않으므로, 폭주가 관측됐다면 지원 여부와 무관하게 유효하다.
Function _CheckFootstepBurst(float deltaTime, bool bCheckLimp)
	int footsteps = currentSampleLeftFootsteps + currentSampleRightFootsteps
	float footstepRate = footsteps as float / deltaTime
	if footsteps >= iFootstepBurstMinCount && footstepRate >= fFootstepBurstRatePerSec
		bFootstepBurstDetected = true
		Debug.Trace("AutoWalk: [JITTER] " + sTickStamp + " Footstep burst: footsteps=" + footsteps + " in " + deltaTime + "s (rate=" + footstepRate + "/s), LeftSteps=" + currentSampleLeftFootsteps + ", RightSteps=" + currentSampleRightFootsteps, 1)
	elseif bCheckLimp && currentNotAlternatingCount >= iLimpBurstCount && currentNotAlternatingCount as float / deltaTime >= fLimpBurstRatePerSec
		bFootstepBurstDetected = true
		Debug.Trace("AutoWalk: [JITTER] " + sTickStamp + " Limp burst: NotAlternatingCount=" + currentNotAlternatingCount + " in " + deltaTime + "s, LeftSteps=" + currentSampleLeftFootsteps + ", RightSteps=" + currentSampleRightFootsteps, 1)
	endif
EndFunction

; 이동평균 창(sampleHistory) 안에서 가장 느린 샘플의 속도. 샘플이 없으면 -1.0.
; 창 평균만 보면 막 멈춰 서기 시작한 순간에도 평균이 높게 나오므로, 발자국 진단의 이동 판정에 함께 쓴다.
float Function _GetSlowestSampleSpeed()
	float slowestSampleSpeed = -1.0
	int idx = 0
	int i = 0
	while i < validSampleCount
		idx = (sampleHistoryIndex - 1 - i + iSampleHistorySize) % iSampleHistorySize
		if slowestSampleSpeed < 0.0 || sampleHistory[idx].speed < slowestSampleSpeed
			slowestSampleSpeed = sampleHistory[idx].speed
		endif
		i += 1
	endWhile
	return slowestSampleSpeed
EndFunction

; 연속으로 이동한 FootstepCheckDuration 동안 발자국 rate가 minExpectedFootstepRate 아래로 떨어진 적이 없으면
; footstep 이벤트를 지원하는 것으로 판단한다.
; 잘못된 navmesh 등으로 제자리에 멈춰 선 동안은 발자국이 없는 것이 정상이므로 판정하지 않는다. 이동평균 창 안에
; 정지 샘플이 하나라도 섞여 있으면 rate가 희석되므로, 창 전체가 이동 샘플로 채워질 때까지 판정 구간을 다시 시작한다.
; (이전에는 멈춰 선 상태의 낮은 rate로 '미지원'을 확정해 ModLocalData에 영구 저장하는 문제가 있었다.)
var[] Function _CheckFootstep(float leftRatePerSec, float rightRatePerSec, float minExpectedFootstepRate, float distancePerSec, float minDistancePerSec)
	var[] result = new var[2]
	result[0] = False	; bChecked
	result[1] = False	; bFootstepSupported

	if validSampleCount < 2; 이미 ExecuteSample()에서 체크를 하고 있지만 sampleHistory 참조 오류를 차단한다는 의미
		Debug.Trace("AutoWalk: [_CheckFootstep] Not enough samples for footstep check. validSampleCount=" + validSampleCount + ", required=" + iSampleHistorySize, 1)
		return result
	endif

	; 이동 부족 판정: 창 평균 속도 + 창 안의 샘플별 속도
	float slowestSampleSpeed = _GetSlowestSampleSpeed()

	float now = Utility.GetCurrentRealTime()
	if distancePerSec < minDistancePerSec || slowestSampleSpeed < minDistancePerSec
		; 판정 보류. 판정 구간을 지금부터 다시 시작한다.
		; (시작 시각을 갱신하므로 _ProcessFootstepCheck()의 'interrupted by pause' 리셋에도 걸리지 않고, 이동이 재개될 때까지 대기한다.)
		if !bFootstepCheckDeferred
			Debug.Trace("AutoWalk: [_CheckFootstep] Deferred: insufficient movement. WalkSpeed=" + iLastCheckedWalkSpeed + ", DistancePerSec=" + distancePerSec + ", SlowestSampleSpeed=" + slowestSampleSpeed + ", MinDistancePerSec=" + minDistancePerSec + ", LeftRate=" + leftRatePerSec + ", RightRate=" + rightRatePerSec, 1)
			bFootstepCheckDeferred = true
		endif
		fFootstepCheckStartTime = now
		bFootstepCheckRateDropped = false
		return result
	endif
	if bFootstepCheckDeferred
		Debug.Trace("AutoWalk: [_CheckFootstep] Movement resumed. Restarting footstep check window. WalkSpeed=" + iLastCheckedWalkSpeed + ", DistancePerSec=" + distancePerSec + ", SlowestSampleSpeed=" + slowestSampleSpeed, 1)
		bFootstepCheckDeferred = false
	endif

	; 판정 구간 동안 한 번이라도 rate가 떨어지면 기록해 둔다.
	if leftRatePerSec < minExpectedFootstepRate || rightRatePerSec < minExpectedFootstepRate
		if !bFootstepCheckRateDropped
			Debug.Trace("AutoWalk: [_CheckFootstep] Footstep rate dropped while moving. WalkSpeed=" + iLastCheckedWalkSpeed + ", LeftRate=" + leftRatePerSec + ", RightRate=" + rightRatePerSec + ", MinExpectedRate=" + minExpectedFootstepRate + ", DistancePerSec=" + distancePerSec, 1)
		endif
		bFootstepCheckRateDropped = true
	endif

	if now - fFootstepCheckStartTime < fFootstepCheckDuration
		return result
	endif

	result[0] = true
	result[1] = !bFootstepCheckRateDropped
	if result[1]
		Debug.Trace("AutoWalk: [_CheckFootstep] Footstep check passed. WalkSpeed=" + iLastCheckedWalkSpeed + ", LeftRate=" + leftRatePerSec + ", RightRate=" + rightRatePerSec, 1)
	else
		Debug.Trace("AutoWalk: [_CheckFootstep] Footstep check failed. WalkSpeed=" + iLastCheckedWalkSpeed + ", LeftRate=" + leftRatePerSec + ", RightRate=" + rightRatePerSec, 1)
		Debug.Notification("AutoWalk: " + GetFootstepAnimationName(iLastCheckedWalkSpeed) + " animation does not support footstep event.")
	endif
	return result
EndFunction

; return -1: continue, 0-3: restart monitoring with new WalkSpeed, 4: footstep checks complete, restore WalkSpeed,
;        5(EXECUTE_SAMPLE_RESULT_FOOTSTEP_CHECK_ABORTED): check aborted (sneaking), caller must call AbortFootstepCheck()
int Function _ProcessFootstepCheck(int walkSpeed, bool bIsSneaking, bool bIsRunning, float distancePerSec, float yawDeltaPerSec, float leftRatePerSec, float rightRatePerSec, int currentSampleIndex)
	if PlayerRef.IsInCombat()
		; 전투 중에는 패키지가 Travel 애니메이션(걷기)을 강제해 WalkSpeed 변경이 반영되지 않고
		; 발자국 rate도 걷기(0) 기준으로 잘못 측정된다. 진행 중이던 발자국 진단을 즉시 중단한다.
		if iFootstepCheckPhase != 0
			Debug.Trace("AutoWalk: [MONITOR] Combat during footstep check, aborting check.", 1)
			Debug.Notification("AutoWalk: DEBUG: Footstep check aborted due to combat - 1.")
			; 진행 중이던 속도의 결과는 완료 시점에만 기록되므로 중단만 하면 된다.
			; ResetFootstepCheckResults()를 부르면 이미 통과한 속도의 결과까지 지워져 이번 걷기 동안
			; 발자국 기반 지터 감지가 모두 꺼진다. (crazy_dancing_rotating.log: 회전 댄스 30초 미감지)
			iFootstepCheckPhase = 0
			fFootstepCheckStartTime = 0.0
		endif
		return EXECUTE_SAMPLE_RESULT_CONTINUE
	endif
	if iFootstepCheckPhase == 0
		return EXECUTE_SAMPLE_RESULT_CONTINUE
	endif

	; 은신 중에는 발자국 rate가 달라 진단할 수 없고, WalkSpeed 1/3에서는 IsRunning()이 계속 false라 phase 1에서 멈춘다.
	; - 은신 모드(Sneak=1)이거나 측정 중(phase 2)이면 진단을 중단하고 유저 WalkSpeed로 되돌린다.
	; - phase 1인데 Sneak=0이면 출발 직후 ReservePlayer()가 은신을 풀기 전일 수 있으므로 풀릴 때까지 기다린다.
	if bIsSneaking && (iFootstepCheckPhase == 1 || iFootstepCheckPhase == 2)
		if iFootstepCheckPhase == 2 || AutoWalkScript.Sneak == 1
			Debug.Trace("AutoWalk: [MONITOR] Player is sneaking during footstep check. Aborting check. phase=" + iFootstepCheckPhase + ", Sneak=" + AutoWalkScript.Sneak, 1)
			return EXECUTE_SAMPLE_RESULT_FOOTSTEP_CHECK_ABORTED
		endif
		return EXECUTE_SAMPLE_RESULT_CONTINUE
	endif

	; 과적 중에는 WalkSpeed 0 외의 속도로 진단을 진행하지 않는다. (걷기는 그 속도에서 가능)
	if bOverEncumbered && walkSpeed != 0
		return EXECUTE_SAMPLE_RESULT_CONTINUE
	endif

	if iFootstepCheckPhase > 0 && fFootstepCheckStartTime > 0.0
		float elapsed = Utility.GetCurrentRealTime() - fFootstepCheckStartTime
		if elapsed > fFootstepCheckDuration * 2.0
			; 진단을 버리면(phase 0) WalkSpeed가 진단용 속도로 남고 키 입력 제한도 풀리므로, 버리지 않고 phase 1부터 다시 잰다.
			Debug.Trace("AutoWalk: [MONITOR] Footstep check interrupted by pause. Restarting check from phase 1. elapsed=" + elapsed, 1)
			fFootstepCheckStartTime = 0.0
			iFootstepCheckPhase = 1
		endif
	endif

	if iFootstepCheckPhase == 1
		float minDistance = GetFootstepCheckMinDistance(walkSpeed)
		; 창 평균뿐 아니라 창 안의 모든 샘플이 이동 중이어야 진단을 시작한다.
		; 평균만 보면 막 멈춰 서기 시작한 순간(최신 샘플 이동거리 2.4, 창 평균 65)에 phase 2로 넘어가
		; 시작하자마자 _CheckFootstep()이 이동 부족으로 보류하고, 그대로 지터 -> ResetPathing으로 이어졌다.
		; (Papyrus.0.log 2026-11-29 17:17:54, gen=951) phase 2의 _CheckFootstep()과 같은 기준을 쓴다.
		float slowestSampleSpeed = _GetSlowestSampleSpeed()
		if distancePerSec >= minDistance && slowestSampleSpeed >= minDistance && yawDeltaPerSec < 10.0
			if bIsRunning == GetExpectedRunning(walkSpeed)
				string walkRunAnimationName = GetFootstepAnimationName(walkSpeed)
				Debug.Notification("AutoWalk: Footstep check in progress, please wait...")
				iFootstepCheckPhase = 2
				Debug.Trace("AutoWalk: [MONITOR] Footstep check started for WalkSpeed=" + walkSpeed + ". MinDistance=" + minDistance + ", DistancePerSec=" + distancePerSec + ", SlowestSampleSpeed=" + slowestSampleSpeed + ", YawDeltaPerSec=" + yawDeltaPerSec, 1)
			else
				; 방향전환 중일때 IsRunning이 일시적으로 ExpectedRunning과 반대로 나오는 경우가 있다. 문제로 보아야 하나? 일단 무시하고 진행. 로그는 남긴다.
				Debug.Trace("AutoWalk: [MONITOR] Footstep check skipped due to unexpected player state. WalkSpeed=" + walkSpeed + ", IsRunning=" + bIsRunning + ", ExpectedRunning=" + GetExpectedRunning(walkSpeed), 1)
				;iFootstepCheckPhase = 0
			endif
		endif
		return EXECUTE_SAMPLE_RESULT_CONTINUE
	endif

	if iFootstepCheckPhase == 2
		if !IsFootstepCheckDone(walkSpeed)
			if fFootstepCheckStartTime == 0.0
				fFootstepCheckStartTime = Utility.GetCurrentRealTime()
				bFootstepCheckRateDropped = false
				bFootstepCheckDeferred = false
			endif
			var[] footstepCheckResult = _CheckFootstep(leftRatePerSec, rightRatePerSec, GetExpectedFootstepRate(walkSpeed), distancePerSec, GetFootstepCheckMinDistance(walkSpeed))
			if walkSpeed == 0
				bWalkFootstepChecked = footstepCheckResult[0]
				bWalkFootstepSupported = footstepCheckResult[1]
			elseif walkSpeed == 1
				bFastWalkFootstepChecked = footstepCheckResult[0]
				bFastWalkFootstepSupported = footstepCheckResult[1]
			elseif walkSpeed == 2
				bJogFootstepChecked = footstepCheckResult[0]
				bJogFootstepSupported = footstepCheckResult[1]
			elseif walkSpeed == 3
				bRunFootstepChecked = footstepCheckResult[0]
				bRunFootstepSupported = footstepCheckResult[1]
			endif
			if footstepCheckResult[0]
				; 과적 중 측정된 진단 결과는 정상 걷기와 기준이 다를 수 있으므로
				; ModLocalData에 영구 저장하지 않는다. (메모리 플래그는 이번 걷기 세션에만 사용)
				if bOverEncumbered
					Debug.Trace("AutoWalk: [MONITOR] Not persisting footstep check result measured while overencumbered.", 1)
				else
					SaveFootstepCheckResult(walkSpeed)
				endif
				string resultStr = "Unknown"
				if IsFootstepSupported(walkSpeed)
					resultStr = "Supported"
				else
					resultStr = "Not Supported"
				endif
				Debug.Notification("AutoWalk: Footstep check result for " + GetFootstepAnimationName(walkSpeed) + ": " + resultStr)
				fFootstepCheckStartTime = 0.0
				if bOverEncumbered
					; 과적 중에는 WalkSpeed 0만 유효하므로 이후 속도로 전진하지 않고 진단을 종료한다.
					Debug.Trace("AutoWalk: [MONITOR] Overencumbered, stopping footstep check sequence after WalkSpeed 0.", 1)
					iFootstepCheckPhase = 3
				else
					int nextSpeed = FindNextUncheckedFootstepSpeed(walkSpeed + 1)
					if nextSpeed >= 0
						return nextSpeed
					else
						iFootstepCheckPhase = 3
					endif
				endif
			else
			endif
		else
			; already checked while in phase 2 (shouldn't happen); advance to next unchecked
			fFootstepCheckStartTime = 0.0
			if bOverEncumbered
				iFootstepCheckPhase = 3
			else
				int nextSpeed = FindNextUncheckedFootstepSpeed(walkSpeed + 1)
				if nextSpeed >= 0
					return nextSpeed
				else
					iFootstepCheckPhase = 3
				endif
			endif
		endif
		return EXECUTE_SAMPLE_RESULT_CONTINUE
	endif

	if iFootstepCheckPhase == 3
		iFootstepCheckPhase = 0
		return EXECUTE_SAMPLE_RESULT_FOOTSTEP_CHECKS_COMPLETE
	endif

	return EXECUTE_SAMPLE_RESULT_CONTINUE 
EndFunction

Event OnTimer(int timerID)
	if timerID == TIMER_MONITOR_JITTER
		; CancelTimer()는 이미 큐에 들어간 타이머 이벤트를 취소하지 못한다. CleanupAfterWalking() 이후에 도착한
		; 틱이 지터를 판정해 ResetPathing()을 부르면 정지 후 플레이어가 AI-driven 상태로 남아 조작이 먹통된다.
		if !bIsPreparedForWalking
			Debug.Trace("AutoWalk: OnTimer: Monitor tick after CleanupAfterWalking(). Ignoring.", 1)
			return
		endif
		; 전투 중인데 scene.OnEnd가 오지 않아 WALKING 상태에 갇혀 계속 걷는 경우를 먼저 잡는다.
		; (정지를 시작하면 이 틱의 나머지 처리는 건너뛴다.)
		if TryStopForCombat()
			return
		endif
		; NPC 대화 중에는 플레이어가 멈춰 있으므로 지터로 오판정해 ResetPathing()(SetPlayerAIDriven 토글)을
		; 부르면 대화가 끊긴다. 정지 처리는 AutoWalk의 DialogueMenu 이벤트가 하므로 여기서는 샘플링만 건너뛴다.
		if UI.IsMenuOpen("DialogueMenu")
			Debug.Trace("AutoWalk: [MONITOR] " + _Stamp() + " In dialogue. Skipping sample.", 1)
			if AutoWalkScript.TryStopForDialogue()
				return
			endif
			if AutoWalkScript.IsWalking()
				StartTimer(fMonitorInterval, TIMER_MONITOR_JITTER)
			endif
			return
		endif
		; 걷는 도중 무기가 drawn 상태가 됐으면 집어넣고 길찾기를 재시작한다. (True Third Person 대응)
		if TryRecoverFromWeaponDrawn()
			return
		endif
		; 과적 안전망 폴링: OnItemAdded/OnItemRemoved 이벤트만으로는 다른 모드 디버프가 CarryWeight 임계값을
		; 바꾸는 경우를 감지하지 못하므로, 걷는 동안엔 fEncumbranceCheckInterval마다 한 번씩만 재계산한다.
		; 여기서의 비교는 단순 시간 차이라 매 틱 저렴하고, GetInventoryWeight()는 간격마다만 호출된다.
		; 전투 중에는 발자국 진단을 진행하지 않는다. 진행 중이던 체크가 있으면 초기화해
		; 잘못된 속도/rate로 진단이 오염되는 것을 막는다. (진단은 전투가 끝난 뒤 재시도)
		if PlayerRef.IsInCombat()
			if iFootstepCheckPhase != 0
				Debug.Trace("AutoWalk: [MONITOR] Combat detected in monitor timer, aborting footstep check.", 1)
				Debug.Notification("AutoWalk: DEBUG: Footstep check aborted due to combat - 2.")
				iFootstepCheckPhase = 0
				fFootstepCheckStartTime = 0.0
			endif
		endif
		if iFootstepCheckPhase == 0
			float now = Utility.GetCurrentRealTime()
			if LastEncumbranceCheckTime < 0.0 || now - LastEncumbranceCheckTime >= fEncumbranceCheckInterval
				LastEncumbranceCheckTime = now
				CheckEncumbranceState()
			endif
		endif
		MonitorResult result = ExecuteSample(AutoWalkScript.WalkSpeed, PlayerRef.IsSneaking(), PlayerRef.IsRunning())
		int rc = result.resultCode
		if rc == EXECUTE_SAMPLE_RESULT_JITTER_DETECTED
			Debug.Trace("AutoWalk: OnTimer: " + sTickStamp + " Jitter detected! Call ResetPathing(): TryCount=" + ResetPathingTryCount, 1)
			; 마지막 지터 리셋 위치에서 충분히 벗어났으면 그 리셋은 성공한 것이므로 누적 카운트를 초기화한다.
			; 같은 자리에서 반복되는 지터만 카운트가 쌓인다.
			float resetDX = PlayerRef.GetPositionX() - fLastJitterResetX
			float resetDY = PlayerRef.GetPositionY() - fLastJitterResetY
			float movedSinceReset = Math.sqrt(resetDX * resetDX + resetDY * resetDY)
			if ResetPathingTryCount > 0 && movedSinceReset > fResetRetryProgressDistance
				Debug.Trace("AutoWalk: OnTimer: Moved " + movedSinceReset + " since last jitter reset. Clearing TryCount.", 1)
				ResetPathingTryCount = 0
			endif
			if ResetPathingTryCount >= iMaxJitterResetRetry
				Debug.Trace("AutoWalk: OnTimer: Max ResetPathingTryCount reached. giving up.", 1)
				if AutoWalkScript.IsWalking()
					var[] eventData = new var[1]
					eventData[0] = "NavigationFailure"
					SendCustomEvent("MonitoringStopped", eventData)
				endif
				StopMonitoring()
			else
				StopMonitoring()
				ResetPathingTryCount += 1
				Debug.Trace("AutoWalk: OnTimer: ResetPathingTryCount=" + ResetPathingTryCount, 1)
				LastResetPathingTime = Utility.GetCurrentRealTime()
				fLastJitterResetX = PlayerRef.GetPositionX()
				fLastJitterResetY = PlayerRef.GetPositionY()
				; 1인칭 전환은 빼면 안 된다. 2026-12-06에 1인칭 전환 없이 ResetPathing(false, false)만 해 보았더니
				; 가구가 모인 곳에서 5번 연속(03:42:37~03:43:45) 리셋 뒤에도 그대로 서 있었다.
				; 1인칭 전환이 있을 때는 같은 곳에서 리셋 5~6초 뒤에 출발했다.
				ResetPathing(true, false)
				if AutoWalkScript.IsWalking()
					StartMonitoring()
				endif
			endif
		elseif rc == EXECUTE_SAMPLE_RESULT_CONTINUE
			if AutoWalkScript.IsWalking()
				StartTimer(fMonitorInterval, TIMER_MONITOR_JITTER)
			else
				Debug.Trace("AutoWalk: OnTimer: Stopping jitter monitor: bWalking=false before StopJitterMonitor()?", 1)
				StopMonitoring()
			endif
		elseif rc == EXECUTE_SAMPLE_RESULT_WALK_SPEED_CHANGED
			AutoWalkScript.WalkSpeed = result.newWalkSpeed
			Debug.Trace("AutoWalk: OnTimer: WalkSpeed changed during footstep check: newWalkSpeed=" + result.newWalkSpeed + ". Restarting jitter monitor.", 1)
			if AutoWalkInputLayer != None
				if GetExpectedRunning(result.newWalkSpeed, true)
					Debug.Trace("AutoWalk: OnTimer: WalkSpeed changed to " + result.newWalkSpeed + ". Enabling running and sprinting.", 1)
					AutoWalkInputLayer.EnableRunning(true)
					AutoWalkInputLayer.EnableSprinting(true)
				else
					Debug.Trace("AutoWalk: OnTimer: WalkSpeed changed to " + result.newWalkSpeed + ". Disabling running and sprinting.", 1)
					AutoWalkInputLayer.EnableRunning(false)
					AutoWalkInputLayer.EnableSprinting(false)
				endif
			endif
			StopMonitoring()
			if AutoWalkScript.IsWalking()
				ResetPathing(false, false)
			endif
			if AutoWalkScript.IsWalking()
				StartMonitoring()
			endif
		elseif rc == EXECUTE_SAMPLE_RESULT_FOOTSTEP_CHECK_ABORTED
			Debug.Notification("AutoWalk: Footstep check postponed - not available while sneaking.")
			StopMonitoring()
			AbortFootstepCheck(bResetPathing = AutoWalkScript.IsWalking())
			if AutoWalkScript.IsWalking()
				StartMonitoring()
			endif
		elseif rc == EXECUTE_SAMPLE_RESULT_FOOTSTEP_CHECKS_COMPLETE
			Debug.Trace("AutoWalk: OnTimer: Footstep checks complete. Restoring WalkSpeed.", 1)
			Debug.Notification("AutoWalk: Footstep checks complete.")
			if bWalkSpeedRestoreScheduled
				Debug.Trace("AutoWalk: [MONITOR] Restoring WalkSpeed scheduled.", 1)
				StartTimer(0.1, TIMER_RESTORE_WALK_SPEED)
			endif
			if AutoWalkScript.IsWalking()
				StartTimer(fMonitorInterval, TIMER_MONITOR_JITTER)
			else
				StopMonitoring()
			endif
		endif
	elseif timerID == TIMER_RESTORE_WALK_SPEED
		bWalkSpeedRestoreScheduled = false
		if AutoWalkInputLayer != None
			Debug.Trace("AutoWalk: OnTimer: Deleting AutoWalkInputLayer", 1)
			AutoWalkInputLayer.EnableRunning(true)
			AutoWalkInputLayer.EnableSprinting(true)
			AutoWalkInputLayer.Delete()
			AutoWalkInputLayer = None
		endif
		if AutoWalkScript.WalkSpeed != WalkSpeedSave
			Debug.Trace("AutoWalk: OnTimer: Restoring WalkSpeed to " + WalkSpeedSave, 1)
			AutoWalkScript.WalkSpeed = WalkSpeedSave
			ResetPathing(force1stPerson = false, withIdle = false)
		else
			Debug.Trace("AutoWalk: OnTimer: WalkSpeed is already " + AutoWalkScript.WalkSpeed + ", no restoration needed.", 1)
		endif
	elseif timerID == TIMER_RESTORE_3RD_PERSON
		; 정상 이동이 확인되지 않은 채 절대 상한 시간이 지났다. (예전 버전의 세이브에 남아 있던 타이머도 여기로 온다.)
		bRestore3rdPending = true
		_Restore3rdPersonNow("hard limit")
		; [실험 2026-12-06] 예전에는 여기서 ResetPathing(false, false)을 한 번 더 호출했다. 1인칭 리셋으로 이미 출발한
		; 캐릭터를 다시 세워서 복구가 늦어지므로(로그 03:10:10: 달리던 중 4초 정지, 03:14:36: 다시 완전히 멈춤) 뺐다.
		; 처음 뺐을 때 출발 직후 미끄러짐(걷는 동작 없이 이동)이 나와서 되살렸지만, 이 호출이 있는 빌드에서도
		; 같은 미끄러짐이 나왔다(로그 04:46:23). 따라서 이 호출이 미끄러짐을 막는다는 근거는 없다.
		; 미끄러짐은 ExecuteSample()의 조기 판정(iSlideSampleLimit)이 잡는다.
		; 뺀 뒤 미끄러짐이 눈에 띄게 잦아지면 되살릴 것.
	elseif timerID == TIMER_OVER_ENCUMBRANCE_CHECK
		Debug.Trace("AutoWalk: OnTimer: Checking over encumbrance...") 
		CheckEncumbranceState()
	endif
EndEvent

; 전투 중인데 scene.OnEnd가 오지 않아 WALKING 상태에 갇혀 계속 걷는 경우를 위한 안전망.
; AutoWalk의 정상 전투 정지 경로(CheckCombatStateAndStop)를 호출해 No Aggro/CombatWarning 가드,
; 경고 메시지, STOPPING 정리 로직을 그대로 재사용한다. 정지를 시작했으면 true를 반환한다.
bool Function TryStopForCombat()
	if PlayerRef.IsInCombat() && !AutoWalkScript.bCaptive && AutoWalkScript.bCombatWarning && AutoWalkScript.IsWalking() && AutoWalkScript.GetState() != "STOPPING"
		Debug.Trace("AutoWalk: [MONITOR] In combat while walking. Requesting combat stop.", 1)
		AutoWalkScript.CheckCombatStateAndStop(true)
		return true
	endif
	return false
EndFunction

; 주변의 Load Door 위치를 모은다. 문 하나마다 네이티브 호출이 몇 번씩 들어가 수 초가 걸릴 수 있으므로
; 샘플링 타이머를 막지 않게 CallFunctionNoWait로 따로 돌린다.
Function _ScanLoadDoors()
	float cx = PlayerRef.X
	float cy = PlayerRef.Y
	Cell playerCell = PlayerRef.GetParentCell()
	WorldSpace playerWS = PlayerRef.GetWorldSpace()
	bool interior = PlayerRef.IsInInterior()
	string[] types = new string[1]
	types[0] = "DOOR"
	ObjectReference[] refs = GardenOfEden2.FindAllReferencesWithFormType(types, PlayerRef, fDoorScanRadius)
	float[] tx = new float[64]
	float[] ty = new float[64]
	float[] tz = new float[64]
	int n = 0
	int total = 0
	int sameSpaceCount = 0
	if refs != None
		total = refs.Length
		int i = 0
		; 걷기가 끝나면 남은 문은 볼 필요가 없다.
		while i < total && n < 64 && bIsPreparedForWalking
			ObjectReference d = refs[i]
			if d != None
				; 좌표만 우연히 가까운 다른 공간의 문(대부분)을 먼저 뺀다.
				bool sameSpace = false
				if interior
					sameSpace = d.GetParentCell() == playerCell
				else
					sameSpace = d.GetWorldSpace() == playerWS
				endif
				if sameSpace
					sameSpaceCount += 1
					if _IsLoadDoor(d)
						tx[n] = d.X
						ty[n] = d.Y
						tz[n] = d.Z
						n += 1
					endif
				endif
			endif
			i += 1
		endWhile
	endif
	fDoorX = tx
	fDoorY = ty
	fDoorZ = tz
	iDoorCount = n
	fDoorScanX = cx
	fDoorScanY = cy
	bDoorScanValid = true
	if bIsPreparedForWalking
		_ScanGates(cx, cy, playerCell, playerWS, interior)
	endif
	bDoorScanRunning = false
	Debug.Trace("AutoWalk: [DOOR] Scan done at (" + cx as int + ", " + cy as int + "): doors=" + total + ", sameSpace=" + sameSpaceCount + ", loadDoors=" + n + ", took=" + (Utility.GetCurrentRealTime() - fDoorScanStartTime) + "s", 1)
EndFunction

; 주변의 Autoload Door(문 없는 게이트)를 베이스 폼으로 찾는다. _ScanLoadDoors()의 끝에서 이어서 돈다.
Function _ScanGates(float cx, float cy, Cell playerCell, WorldSpace playerWS, bool interior)
	if !bAutoDoorBasesLoaded || AutoDoorBase1 == None
		_LoadAutoDoorBases()
	endif
	Form[] bases = new Form[3]
	bases[0] = AutoDoorBase1
	bases[1] = AutoDoorBase2
	bases[2] = AutoDoorBase3
	ObjectReference[] refs = GardenOfEden2.FindAllReferencesByArray(bases, PlayerRef, fGateScanRadius)
	float[] gx = new float[8]
	float[] gy = new float[8]
	ObjectReference[] gr = new ObjectReference[8]
	int n = 0
	int total = 0
	if refs != None
		total = refs.Length
		int i = 0
		while i < total && n < 8 && bIsPreparedForWalking
			ObjectReference d = refs[i]
			if d != None
				bool sameSpace = false
				if interior
					sameSpace = d.GetParentCell() == playerCell
				else
					sameSpace = d.GetWorldSpace() == playerWS
				endif
				if sameSpace
					gx[n] = d.X
					gy[n] = d.Y
					gr[n] = d
					Debug.Trace("AutoWalk: [DOOR] Gate " + d + " at (" + gx[n] as int + ", " + gy[n] as int + ", " + d.Z as int + ")", 1)
					n += 1
				endif
			endif
			i += 1
		endWhile
	endif
	; 목적지가 다른 공간(다른 월드스페이스/실내)에 있을 때만 게이트를 지나갈 이유가 있다.
	bool other = false
	ObjectReference dst = AutoWalkScript.DstMarker.GetReference()
	if dst != None
		if dst.IsInInterior() || interior
			other = dst.GetParentCell() != playerCell
		else
			other = dst.GetWorldSpace() != playerWS
		endif
	endif
	fGateX = gx
	fGateY = gy
	GateRefs = gr
	iGateCount = n
	bDstInOtherSpace = other
	; fGatePrevDist는 지우지 않는다. 스캔은 500 유닛마다 다시 도는데, 그때마다 지우면 스캔 직후 샘플에서는
	; "거리가 줄고 있는지"를 알 수 없어 발동이 한 샘플 늦어진다. (공간이 바뀔 때는 다른 곳에서 지운다.)
	Debug.Trace("AutoWalk: [DOOR] Gate scan: found=" + total + ", sameSpace=" + n + ", dstInOtherSpace=" + other, 1)
EndFunction

bool Function _IsLoadDoor(ObjectReference akDoor)
	GardenOfEden3:LoadDoorData ld = GardenOfEden3.GetLoadDoorData(akDoor)
	return ld != None && (ld.destinationdoor != None || ld.transitioninterior != None)
EndFunction

; Autoload Door(문 없는 게이트)를 플레이어로서 직접 통과한다. ExecuteSample()에서 호출.
Function _PassAutoloadDoor()
	ObjectReference gateRef = PendingAutoDoor
	PendingAutoDoor = None
	if gateRef == None || !bIsPreparedForWalking
		return
	endif
	; 걷기를 완전히 멈추고(Scene 정지, ReleasePlayer) 평범한 플레이어로 게이트를 넘은 다음 다시 출발한다.
	; 실제 통과는 AutoWalk의 GATEPASS 상태가 한다.
	; 참고(2026-12-13): 처음에는 Scene을 둔 채 AI 구동만 껐다 켜며 넘었다(Activate, 게이트 자리에 놓기 모두 통과는 됐다).
	; 그 무렵 "게이트를 넘은 세션에서 다음에 Diamond City를 불러오면 크래시"가 나서 이 방식으로 바꿨는데, 크래시의 진짜
	; 원인은 게이트가 아니라 AutoWalkMarkerDB.GetGroundZ()의 PreloadExteriorCell()이었다. 그러니 예전 방식이
	; 위험하다는 근거는 없다. 지금 방식을 둔 것은 속도 변경 때의 재시작(RESTARTING)과 구조가 같아 상태가 단순하고,
	; 게임에서 확인된 것이 이 방식이기 때문이다.
	Debug.Trace("AutoWalk: [DOOR] " + sTickStamp + " Autoload door ahead: " + gateRef + ". Stopping the walk to pass it as the player.", 1)
	bGatePassInProgress = true
	fGatePassStartTime = Utility.GetCurrentRealTime()
	Var[] args = new Var[1]
	args[0] = gateRef
	; AutoWalk가 이 스크립트를 다시 부르므로(서로 기다리다 멈추지 않게) 기다리지 않고 부른다.
	AutoWalkScript.CallFunctionNoWait("PassGateWhileWalking", args)
EndFunction

; AutoWalk의 GATEPASS가 끝났을 때(통과했든 못 했든) 부른다.
Function OnGatePassDone(bool passed)
	Debug.Trace("AutoWalk: [DOOR] OnGatePassDone(): passed=" + passed + ", cell=" + PlayerRef.GetParentCell() + ", realTime=" + (Utility.GetCurrentRealTime() - fGatePassStartTime) + "s", 1)
	; 모아 둔 문은 이전 공간의 것이다. 도착 지점 바로 뒤의 짝 문으로 되돌아가지 않게 잠시 막는다.
	; (통과하지 못했을 때도 같은 게이트로 곧바로 다시 시도하지 않게 막는다.)
	iDoorCount = 0
	iGateCount = 0
	fGatePrevDist = -1.0
	bDoorScanValid = false
	bDoorPrevValid = false
	bNearLoadDoor = false
	bAutoDoorGuard = true
	fAutoDoorGuardX = PlayerRef.X
	fAutoDoorGuardY = PlayerRef.Y
	ResetPositionHistory()
	ResetFootstepCounters()
	HoldIdleCheck(10.0)
	bGatePassInProgress = false
EndFunction

Function _LoadAutoDoorBases()
	bAutoDoorBasesLoaded = true
	AutoDoorBase1 = Game.GetFormFromFile(0x0001ED77, "Fallout4.esm")  ; AutoloadDoor
	AutoDoorBase2 = Game.GetFormFromFile(0x0007ECFC, "Fallout4.esm")  ; AutoloadDoorNoText
	if Game.IsPluginInstalled("DLCCoast.esm")
		AutoDoorBase3 = Game.GetFormFromFile(0x0005707E, "DLCCoast.esm") ; DLC03_AutoloadDoorMinUse
	endif
EndFunction

; ExecuteSample()에서 샘플마다 호출. 모아 둔 문 좌표와 방금 샘플의 플레이어 위치(lastPosition*)만으로 계산한다.
Function _UpdateLoadDoorProximity()
	float px = lastPositionX
	float py = lastPositionY
	float pz = lastPositionZ

	; 스캔 위치에서 멀어졌으면(문/게이트로 순간이동한 경우 포함) 다시 모은다.
	float sdx = px - fDoorScanX
	float sdy = py - fDoorScanY
	float scanDist = Math.sqrt(sdx * sdx + sdy * sdy)
	if bDoorScanValid && scanDist > fDoorScanRadius
		; 모아 둔 좌표는 이제 다른 곳의 것이다.
		bDoorScanValid = false
		iDoorCount = 0
		iGateCount = 0
		fGatePrevDist = -1.0
	endif
	if !bDoorScanValid || scanDist > fDoorRescanMove
		float now = Utility.GetCurrentRealTime()
		float running = now - fDoorScanStartTime
		if bIsPreparedForWalking && (!bDoorScanRunning || running < 0.0 || running > fDoorScanTimeout)
			bDoorScanRunning = true
			fDoorScanStartTime = now
			CallFunctionNoWait("_ScanLoadDoors", new Var[0])
		endif
	endif

	if bAutoDoorGuard
		float gdx = px - fAutoDoorGuardX
		float gdy = py - fAutoDoorGuardY
		if gdx * gdx + gdy * gdy > fAutoDoorGuardDistance * fAutoDoorGuardDistance
			bAutoDoorGuard = false
		endif
	endif

	float mvx = 0.0
	float mvy = 0.0
	float mlen = 0.0
	bool bDoorPrevWasValid = bDoorPrevValid
	if bDoorPrevValid
		mvx = px - fDoorPrevX
		mvy = py - fDoorPrevY
		mlen = Math.sqrt(mvx * mvx + mvy * mvy)
	endif
	fDoorPrevX = px
	fDoorPrevY = py
	bDoorPrevValid = true

	; 게이트(Autoload Door): 가장 가까운 게이트까지의 거리가 줄어들고 있고 fAutoDoorDistance 안이면 직접 통과시킨다.
	if iGateCount > 0 && bDstInOtherSpace && !bAutoDoorGuard && PendingAutoDoor == None
		float gateDist = -1.0
		int gateIdx = -1
		int g = 0
		while g < iGateCount
			float gdx2 = fGateX[g] - px
			float gdy2 = fGateY[g] - py
			float gd = Math.sqrt(gdx2 * gdx2 + gdy2 * gdy2)
			if gateIdx < 0 || gd < gateDist
				gateDist = gd
				gateIdx = g
			endif
			g += 1
		endWhile
		if gateDist < fAutoDoorDistance && fGatePrevDist >= 0.0 && gateDist < fGatePrevDist - 5.0
			Debug.Trace("AutoWalk: [DOOR] " + sTickStamp + " Approaching a gate: dist=" + gateDist + " (prev=" + fGatePrevDist + ")", 1)
			PendingAutoDoor = GateRefs[gateIdx]
		endif
		fGatePrevDist = gateDist
	endif

	bool near = false
	bool closeToDoor = false
	bool moving = !bDoorPrevWasValid || mlen > 5.0
	float nearDist = 0.0
	int i = 0
	while i < iDoorCount && !near
		float dz = fDoorZ[i] - pz
		if dz < fDoorMaxZDiff && dz > -fDoorMaxZDiff
			float dx = fDoorX[i] - px
			float dy = fDoorY[i] - py
			float d = Math.sqrt(dx * dx + dy * dy)
			if d < fDoorCloseDistance
				near = true
				closeToDoor = true
			elseif d < fDoorAheadDistance && mlen > 5.0 && mlen < fDoorAheadDistance
				float along = (dx * mvx + dy * mvy) / mlen
				if along > 0.0 && Math.Abs(dx * mvy - dy * mvx) / mlen < fDoorAheadLateral
					near = true
				endif
			endif
			nearDist = d
		endif
		i += 1
	endWhile

	if near
		if GardenOfEden.Is3rdPersonVisible()
			Debug.Trace("AutoWalk: [DOOR] " + sTickStamp + " Approaching a load door (dist=" + nearDist + "). Forcing 1st person.", 1)
			Game.ForceFirstPerson()
			_Request3rdPersonRestore()
		elseif bRestore3rdPending
			; 문 근처에 있는 동안은 3인칭 복귀를 미룬다(절대 상한 타이머도 다시 건다).
			_Request3rdPersonRestore()
		endif
	elseif bNearLoadDoor
		Debug.Trace("AutoWalk: [DOOR] " + sTickStamp + " Left the load door area. restorePending=" + bRestore3rdPending, 1)
	endif
	bNearLoadDoor = near

	; 문 바로 앞에서 움직이지 않고 서 있는 시간을 잰다.
	if closeToDoor && !moving
		float now = Utility.GetCurrentRealTime()
		if fDoorIdleStartTime < 0.0 || now < fDoorIdleStartTime
			fDoorIdleStartTime = now
		elseif now - fDoorIdleStartTime >= fDoorStallTime
			Debug.Trace("AutoWalk: [DOOR] " + sTickStamp + " Standing at a load door for " + (now - fDoorIdleStartTime) + "s (dist=" + nearDist + "). Requesting pathing reset.", 1)
			fDoorIdleStartTime = -1.0
			bDoorStallDetected = true
		endif
	else
		fDoorIdleStartTime = -1.0
	endif
EndFunction

function ResetPathing(bool force1stPerson = false, bool withIdle = false)
	Debug.Trace("AutoWalk: ResetPathing(): " + _Stamp() + " Resetting pathing state: force1stPerson=" + force1stPerson + ", withIdle=" + withIdle, 1)
	; 걷기가 끝난 뒤(ReleasePlayer() 이후)에 SetPlayerAIDriven(true)를 하면 플레이어 조작이 먹통된다.
	; 정지 직후 도착한 타이머(TIMER_RESTORE_3RD_PERSON 등)에서 불리는 경우를 여기서 막는다.
	if !bIsPreparedForWalking
		Debug.Trace("AutoWalk: ResetPathing(): Not walking (cleaned up). Skipped.", 1)
		return
	endif
	Game.SetPlayerAIDriven(false)
	PlayerRef.EvaluatePackage(true)
	if withIdle
		PlayerRef.PlayIdle(IdleStop)
		Utility.Wait(0.5)
	endIf

	; 메뉴(Pip-Boy 등)가 열린 상태에서 SetPlayerAIDriven(true)를 하면 메뉴를 닫을 수 없게 된다.
	; 메뉴가 닫힐 때까지 기다린다. (Utility.Wait()는 메뉴 모드에서 시간이 흐르지 않는다.)
	; NPC 대화(DialogueMenu) 중에도 마찬가지로 SetPlayerAIDriven(true)를 하면 대화가 끊기므로 함께 기다린다.
	; (대화가 시작되면 AutoWalk가 걷기를 정지하므로 대기가 끝나면 아래 가드에서 빠져나간다.)
	while Utility.IsInMenuMode() || UI.IsMenuOpen("DialogueMenu")
		Utility.Wait(0.1)
	endWhile

	; 위의 대기 중 락이 풀린 사이 정지 처리가 끝났을 수 있으므로 다시 확인한다.
	if !bIsPreparedForWalking
		Debug.Trace("AutoWalk: ResetPathing(): Walking stopped while resetting. Leaving player AI-driven off.", 1)
		return
	endif
	Game.SetPlayerAIDriven(true)
	if !bIsPreparedForWalking
		; SetPlayerAIDriven(true) 호출 도중 ReleasePlayer()가 먼저 끝난 경우 되돌린다.
		Debug.Trace("AutoWalk: ResetPathing(): Walking stopped during SetPlayerAIDriven(true). Reverting.", 1)
		Game.SetPlayerAIDriven(false)
		PlayerRef.EvaluatePackage(true)
		return
	endif
	bool restore3rdPerson = false
	if force1stPerson
		restore3rdPerson = GardenOfEden.Is3rdPersonVisible()
		if restore3rdPerson
			; GetCameraCurrentZoomOffset is None???
			; Debug.Notification("AutoWalk: Before ForceFirstPerson: zoom=" + GardenOfEden2.GetCameraCurrentZoomOffset())
		endif
		Game.ForceFirstPerson()
	endif
	fLastPathingResetTime = Utility.GetCurrentRealTime()
	PlayerRef.EvaluatePackage(true)
	if restore3rdPerson
		_Request3rdPersonRestore()
	endif
endFunction

; 1인칭으로 강제 전환한 뒤 3인칭 복귀를 예약한다. 실제 복귀는 ExecuteSample()이 정상 이동을 확인했을 때,
; 또는 fRestore3rdMaxWait초 뒤의 타이머에서 한다.
Function _Request3rdPersonRestore()
	bRestore3rdPending = true
	iRestore3rdGoodCount = 0
	fRestore3rdActiveTime = 0.0
	CancelTimer(TIMER_RESTORE_3RD_PERSON)
	StartTimer(fRestore3rdHardLimit, TIMER_RESTORE_3RD_PERSON)
EndFunction

Function _Restore3rdPersonNow(string reason)
	if !bRestore3rdPending
		return
	endif
	bRestore3rdPending = false
	CancelTimer(TIMER_RESTORE_3RD_PERSON)
	Debug.Trace("AutoWalk: OnTimer: Restoring 3rd person view (" + reason + ")", 1)
	Game.ForceThirdPerson()
EndFunction


;/ Player rotation approaches tried, in order:
	1. PlayerRef.SetAngle() - safest option, but triggers a loading screen. Splitting the
	   turn into several small-angle calls does not avoid this.
	2. PlayerRef.SetLookAt() - no loading screen, smooth rotation. Occasionally, near cell
	   boundaries, the player sets off walking in the wrong direction first, then freezes
	   and shudders in place once real pathfinding takes over.
	3. PlayerRef.PathToReference() - no loading screen, smooth rotation. The smaller the
	   afWalkRunPercent value, the smoother the turn; larger values increase the chance the
	   player sets off in the wrong initial direction and never reaches the destination.
	   This can be called from a thread, but syncronization issues can occur.
	   ex) State can go to STOPPING while the thread is still running, and the function returns
	   trying to start walking again.
    4. PlayerRef.DrawWeapon() - no loading screen, smooth rotation. Path Finder will rotate the player to
	   face the destination automatically and perfectly. (DEPRECATED) True Third Person(F4SE, nexus 109159)
	   처럼 무기를 항상 relaxed 상태로 유지하는 모드에서는 드로우 전환이 일어나지 않아 동작하지 않는다.
    5. Game.ForceFirstPerson() - no loading screen. 걷기 시작시 1인칭으로 강제 전환해 정렬한 뒤
	   TIMER_RESTORE_3RD_PERSON(2초)로 3인칭 복귀. 현재 채택한 방식.
	
	Reason for player rotation: If the player is facing the wrong direction in 3rd person when starting to walk,
	   jittering(Crazy Dance) can occur, and the player may not reach the destination.
/;