Scriptname Mors:AutoWalk extends Quest conditional

group Aliases
	referenceAlias property DstMarker auto const mandatory
	{the DstMarker alias on this quest - used as the travel package destination}
	referenceAlias property Traveler auto const mandatory
	{the Traveler alias on this quest - used to add the protective spells and perks to traveling player}
	referenceAlias property Captive auto const mandatory
	{the Captive alias on this quest - used to add Captive faction to traveling player}
endGroup

group References
	idle property IdleStop auto const mandatory
	actor property PlayerRef auto const mandatory
	objectReference property MorsAW_ContainerREF auto const mandatory
	{container in MorsAW_StorageCell reserved for "menu items" for the "Settlements" destination category}
	scene property MorsAW_Scene auto const mandatory
	{the AutoWalk scene on this quest}
endGroup

group Subsystems
	Mors:AWR_JitterMonitor property AWR_JitterMonitor auto const mandatory
	{monitors jitter/footsteps and try to fix jittering issues during walking}
endGroup

group MenuData
	formlist property MorsAW_ListCategories auto const mandatory
	{formlist with misc items serving as menu items for category selection}
	formlist property MorsAW_ListSettlements auto const mandatory
	{formlist with misc items serving as menu items for "Settlements" category}
	formlist property MorsAW_ListOtherAM auto const mandatory
	{formlist with misc items serving as menu items for "Other A-M" category}
	formlist property MorsAW_ListOtherNZ auto const mandatory
	{formlist with misc items serving as menu items for "Other N-Z" category}

	form property MorsAW_MnuSettlements auto const mandatory
	{misc item used as the "Settlements" category selection item.}
	form property MorsAW_MnuOtherAM auto const mandatory
	{misc item used as the "Other" category selection item.}
	form property MorsAW_MnuOtherNZ auto const mandatory
	{misc item used as the "Other" category selection item.}
	Form Property MorsAW_MenuCustomDestination Auto Const
	{misc item used as the "Custom Destination" category selection item.}
endGroup

group MenuData_FarHarbor
	location property DLC03FarHarborWorldLocation auto const
	{top parent location for all Far Harbor}
	formlist property MorsAW_ListCategories_FarHarbor auto const mandatory
	{formlist with misc items serving as menu items for category selection}
	formlist property MorsAW_ListOtherAM_FarHarbor auto const mandatory
	{formlist with misc items serving as menu items for "Far Harbor A-M" category}
	formlist property MorsAW_ListOtherNZ_FarHarbor auto const mandatory
	{formlist with misc items serving as menu items for "Far Harbor N-Z" category}

	form property MorsAW_MnuOtherAM_FarHarbor auto const mandatory
	{misc item used as the "Other" category selection item.}
	form property MorsAW_MnuOtherNZ_FarHarbor auto const mandatory
	{misc item used as the "Other" category selection item.}
endGroup

group MenuData_NukaWorld
	location property DLC04NukaWorldLocation auto const
	{top parent location for all Nuka World}
	formlist property MorsAW_ListCategories_NukaWorld auto const mandatory
	{formlist with misc items serving as menu items for category selection}
	formlist property MorsAW_ListOtherAM_NukaWorld auto const mandatory
	{formlist with misc items serving as menu items for "Nuka World A-M" category}
	formlist property MorsAW_ListOtherNZ_NukaWorld auto const mandatory
	{formlist with misc items serving as menu items for "Nuka World N-Z" category}

	form property MorsAW_MnuOtherAM_NukaWorld auto const mandatory
	{misc item used as the "Other" category selection item.}
	form property MorsAW_MnuOtherNZ_NukaWorld auto const mandatory
	{misc item used as the "Other" category selection item.}
endGroup

group Destinations
	locData[] property Settlements const auto
	locData[] property OtherAM const auto
	locData[] property OtherNZ const auto
	locData[] property OtherAM_FarHarbor const auto
	locData[] property OtherNZ_FarHarbor const auto
	locData[] property OtherAM_NukaWorld const auto
	locData[] property OtherNZ_NukaWorld const auto
endGroup

; Variables used in MCM settings
bool property bCombatWarning = true auto hidden
bool property bRadResistant = true auto hidden conditional
bool property bTrapSafety = true auto hidden conditional
bool property bCaptive = false auto hidden
bool property bInvincible = true auto hidden
float property HotkeyHoldTime = 0.40 auto hidden
bool property bOnlyDiscovered = true auto hidden
bool property bStopMessageBox = false auto hidden

; Variables controlling the traveling style
int property WalkSpeed  = 0 auto conditional hidden ; 0: slow,   1: fast,   2: jogging,   3: running
int property DrawWeapon = 0 auto conditional hidden ; 0: holstered,   1: unholstered
int property Sneak      = 0 auto conditional hidden ; 0: normal,   1: sneaking
; 0: 기존 패키지(MorsAW_PkgSlow/Fast/Jog/Run, 목적지 1024 유닛 앞에서 끝남)
; 1: 가까이 가는 패키지(Addon.esp의 MorsAW_Pkg*Near, 128 유닛)를 쓴다. 로컬 마커(실내 등)일 때만 1.
; 패키지 조건(GetVMQuestVariable ::NearArrival_var)이 이 이름을 읽으므로 이름을 바꾸면 안 된다.
int property NearArrival = 0 auto conditional hidden

struct locData
	objectReference marker
	form miscItem
	objectReference dstMarker
endStruct

string StopReason = ""
string dstName = "" ; to store the name of the last selected destination (primary use in notification when resuming walking)
int TimerMenuKeyDown = 10 ; ID of the hotkey timer
; ----- 메뉴에 먹힌 단축키 뗌(OnControlUp) 감지용 -----
; 단축키를 누르자마자 Pip-Boy를 열면 키를 떼는 이벤트가 메뉴에 먹혀 OnControlUp이 오지 않는다.
; TimerMenuKeyDown은 게임 시간 타이머라 메뉴가 열려 있는 동안 멈췄다가 메뉴를 닫은 뒤에 발동하므로,
; 짧게 눌렀는데도 "길게 누름"으로 처리되어 목적지 메뉴가 떠 버린다.
; 누른 실제 시각과 OnControlUp 수신 여부를 기록해 두고 OnTimer에서 이 경우를 가려낸다.
float HotkeyDownRealTime = 0.0
bool bHotkeyUpSeen = true
float HOTKEY_TIMER_STALL_MARGIN = 2.0 const
CustomEvent SceneStopped ; Custom event we sent from scene.OnEnd() handlers
int iWorldSpace = -1 ; 0: Commonwealth, 1: Far Harbor, 2: Nuka World
bool bStopNotification = true ; whether to show notification/messagebox when walking stops (we toggle this depending on the reason we are stopping - if the reason we stopped is due to user action, we set it to false)

; 속도 조절이 제약(과적/다리 절단 등)으로 막혔음을 알리는 Notification의 스팸 방지용 스로틀.
float LastSpeedBlockedNotifyTime = -100.0
float SPEED_BLOCKED_NOTIFY_COOLDOWN = 2.0 const

int TimerCheckArrival = 20
int TimerStoppingWatchdog = 30 ; STOPPING에서 SceneStopped 미수신 시 강제 정리하는 워치독 타이머
float StoppingWatchdogTimeout = 2.0 const
bool bWalking = false ; MorsAW_Scene.IsPlaying() is not reliable
ObjectReference CurrentCustomDstMarker = None
bool bPlayerInCombat = false

; ----- Stale-event 방지용 -----
; RESTARTING.OnBeginState()에서 재시작이 확정되는 순간 WalkGeneration을 증가시키고
; bWalkingReady를 False로 내린다. WALKING.OnBeginState()가 완전히 끝나야 bWalkingReady가 True가 된다.
; scene.OnEnd() 핸들러들이 SendCustomEvent("SceneStopped")로 보내는 이벤트에는 그 시점의
; WalkGeneration을 실어 보내서, 나중에 실제로 이벤트가 처리될 때 그 사이 재시작이 한 번 더
; 일어났는지(WalkGeneration 불일치) 또는 아직 WALKING 초기화가 끝나지 않았는지(bWalkingReady=false)를
; 판별해 낡은/때이른 이벤트를 무시할 수 있게 한다.
int WalkGeneration = 0
bool bWalkingReady = false
int iSceneStartRetry = 0
int iMaxSceneStartRetry = 3 const
float arrivalCheckInterval = 3.0

bool bContinueWalkingToCustomMarker = false

; ----- 커스텀 목적지 계산에 사용한 Pip-Boy 마커 좌표 -----
; 단축키를 누른 시점과 실제 출발 시점 사이(전투 정리 대기, 메뉴 대기, 로드 직후 지연 등)에 유저가
; Pip-Boy에서 마커를 새로 찍었는지 판별하기 위해 기록한다.
; OnPlayerMapMarkerStateChange 이벤트는 우리 자신의 SetPlayerMapMarker(정적 마커로 스냅)에도 발생하므로
; 이벤트가 아니라 "현재 마커 좌표"를 아래 두 좌표와 비교해서 판정한다.
;   Raw : 목적지를 계산할 때 읽은 마커 좌표
;   Snap: UpdateCustomDestination()에서 우리가 SetPlayerMapMarker로 옮겨 놓은 좌표
float CustomMarkerRawX = 0.0
float CustomMarkerRawY = 0.0
float CustomMarkerSnapX = 0.0
float CustomMarkerSnapY = 0.0
bool bCustomMarkerPosValid = false
float CUSTOM_MARKER_MOVE_TOLERANCE = 50.0 const
; 가까이 가는 패키지(반경 128)를 쓸 때의 도착 판정 거리
float NEAR_ARRIVAL_DISTANCE = 160.0 const
; ----- 가까이 가는 패키지에서 "더 못 간다" 판정 -----
; 마커가 닿을 수 없는 자리(벽/구조물 안, 난간 너머)에 있으면 128 유닛 안으로 들어가지 못해 패키지가 끝나지 않고,
; 지터 감지가 걸릴 때까지 서 있게 된다(2026-12-13 Diamond City 로그: 198 유닛 앞에서 11초 넘게 정지 후 1인칭 리셋).
; 목적지 가까이에서 거리가 변하지 않으면 그 자리가 갈 수 있는 가장 가까운 곳이라고 보고 도착 처리한다.
float NEAR_STALL_MAX_DISTANCE = 400.0 const ; 이 거리 안에서만 판정(멀리서 문 여는 동안 서 있는 것 등을 오인하지 않게)
float NEAR_STALL_TOLERANCE = 8.0 const      ; 타이머 한 번(1초) 사이 거리 변화가 이보다 작으면 정지로 본다
int NEAR_STALL_TICKS = 4 const              ; 연속 횟수
float LastArrivalCheckDist = -1.0
int ArrivalStallCount = 0
; 걷는 도중 유저가 마커를 옮겨서 목적지 재설정(RetargetCustomDestinationWhileWalking)이 메뉴가 닫히기를 기다리는 중인지.
; 기다리는 동안 마커를 여러 번 옮겨도 재설정은 한 번만, 마지막 위치로 한다.
bool bRetargetPending = false
; 단축키 짧게 누름으로 시작한 출발 처리(GetCustomDstMarker() 등 latent 호출)가 아직 진행 중인지.
; 연타하면 OnControlUp이 겹쳐 실행되어 출발이 두 번 걸리므로(A6 테스트 로그: STARTING/WALKING 2회) 겹친 것은 무시한다.
bool bHotkeyStartBusy = false

string DIALOGUE_MENU = "DialogueMenu" const
string PIPBOY_MENU = "PipboyMenu" const
bool bDialogueDuringStart = false ; 출발 준비(PrepareForWalking) 중 대화 시작 감지용

Mors:AutoWalkMarkerDB Property MarkerDBScript Auto const 
Mors:AWR_ThreatDetector Property ThreatDetectorScript Auto const 
Mors:AWR_DstMenu property AWR_DstMenuScript const auto

Event OnQuestInit()
  RegisterForRemoteEvent(PlayerRef, "OnPlayerLoadGame")
  RegisterForRemoteEvent(PlayerRef, "OnCombatStateChanged")
EndEvent

Event OnInit()
  SUP_F4SE.RegisterForSUPEvent("OnPlayerMapMarkerStateChange", self as Form, "Mors:AutoWalk", "OnPlayerMapMarkerStateChange", true, false)
EndEvent

Event Actor.OnPlayerLoadGame(Actor sender)
	SUP_F4SE.RegisterForSUPEvent("OnPlayerMapMarkerStateChange", self as Form, "Mors:AutoWalk", "OnPlayerMapMarkerStateChange", true, false)
	bRetargetPending = false
	bHotkeyStartBusy = false
EndEvent

function ShowMenu() 

	; If we are waiting for combat clear, cancel it
	ThreatDetectorScript.CancelCombatClearWait()

	; Determine where we are (Commonwealth/Nuka World/Far Harbor) and use appropriate function to display the menu
	location _location = PlayerRef.GetCurrentLocation()
	if DLC04NukaWorldLocation != none && _location == DLC04NukaWorldLocation || DLC04NukaWorldLocation.IsChild(_location)

		iWorldSpace = AWR_DstMenuScript.AWR_WORLDSPACE_NUKAWORLD()
	elseIf DLC03FarHarborWorldLocation != none && _location == DLC03FarHarborWorldLocation || DLC03FarHarborWorldLocation.IsChild(_location)

		iWorldSpace = AWR_DstMenuScript.AWR_WORLDSPACE_FARHARBOR()
	else
		iWorldSpace = AWR_DstMenuScript.AWR_WORLDSPACE_COMMONWEALTH()
	endIf

	ScriptObject receiver = self as ScriptObject
	Var[] args = new Var[4]
  	args[0] = receiver as Var
  	args[1] = "OnDestinationSelect" as Var
  	args[2] = iWorldSpace as Var
  	args[3] = bOnlyDiscovered as Var

	AWR_DstMenuScript.CallFunctionNoWait("Open", args)

	; Debug.Trace("============= Commonwealth Settlements ============")
	; dumpLocData(Settlements)
	; Debug.Trace("============= Commonwealth Other ============")
	; dumpLocData(OtherAM)
	; dumpLocData(OtherNZ)
	; Debug.Trace("============= Far Harbor Other ============")
	; dumpLocData(OtherAM_FarHarbor)
	; dumpLocData(OtherNZ_FarHarbor)
	; Debug.Trace("============= Nuka World Other ============")
	; dumpLocData(OtherAM_NukaWorld)
	; dumpLocData(OtherNZ_NukaWorld)
endFunction

function dumpLocData(locData[] debugData)
	;locData[] debugData = SUP_F4SE.MergeArrays(OtherAM_NukaWorld as var[], OtherNZ_NukaWorld as var[]) as locData[] <= broken
	;extract data for data source generation of Entries_Commonwealth, Entries_FarHarbor, Entries_NukaWorld
	int i = 0
	while debugData.length > i
		string name = debugData[i].miscItem.GetName()
		String markerFormID = ""
		String dstMarkerFormID = ""
		if debugData[i].dstMarker
			dstMarkerFormID = GardenOfEden.IntToHex(debugData[i].dstMarker.GetFormId(), false)
		else
			dstMarkerFormID = ""
		endIf
		if debugData[i].marker
			markerFormID = GardenOfEden.IntToHex(debugData[i].marker.GetFormId(), false)
		else
			markerFormID = ""
		endIf
		Debug.Trace( markerFormID + "," + dstMarkerFormID + "," + name, 1)
		i = i + 1
	endWhile
	return
endfunction

function OnDestinationSelect(int callback_type, var [] args)
	Debug.Trace("AutoWalk: OnDestinationSelect(): callback_type=" + callback_type + ", args=" + args, 1)
	AWR_DstMenuScript.CallFunctionNoWait("Close", None)
	if callback_type == AWR_DstMenuScript.AWR_CALLBACK_TYPE_DSTENTRY()
		AWR_DstMenu:DstEntry entry = args[0] as AWR_DstMenu:DstEntry
		if entry == None
			; user clicked custom destination
			CurrentCustomDstMarker = GetCustomDstMarker()
			Debug.Trace("AutoWalk: OnDestinationSelect: custom marker=" + CurrentCustomDstMarker, 1)
			if CurrentCustomDstMarker
				dstName = "Custom Destination"
				StartWalkingToCustomMarker(CurrentCustomDstMarker)
				bContinueWalkingToCustomMarker = true
			endif
		else
			; arg is DstEntry
			bContinueWalkingToCustomMarker = false
			; 이전 커스텀 목적지를 잊는다. 남겨 두면 도착 판정(TimerCheckArrival)과 SceneStopped(WALKING)의
			; 거리 계산이 메뉴에서 고른 목적지가 아니라 예전 커스텀 마커 기준으로 이루어진다.
			CurrentCustomDstMarker = None
			bCustomMarkerPosValid = false
			Debug.Trace("AutoWalk: OnDestinationSelect: entry=" + entry, 1)
			dstName = entry.name
			if entry.dstMarker
				DstMarker.ForceRefTo(entry.dstMarker)
			else
				Debug.Trace("AutoWalk: OnDestinationSelect: searching for marker fix for " + entry.marker.GetFormId() )
				float [] fix = MarkerDBScript.GetMarkerFix(entry.marker)
				if fix && fix.Length > 2
      				entry.marker.SetPosition(fix[0], fix[1], fix[2])
      				Debug.Trace("AutoWalk: OnDestinationSelect: marker fix found: (" + fix[0] +"," + fix[0] + "," + fix[0] + ")", 1)
    			endif
				DstMarker.ForceRefTo(entry.marker)
			endIf
			StartWalking()
		endif
	elseIf callback_type == AWR_DstMenuScript.AWR_CALLBACK_TYPE_CANCEL()
		Debug.Trace("AutoWalk: OnDestinationSelect: user cancelled or error occurred", 1)
	else
		Debug.Trace("AutoWalk: OnDestinationSelect: unknown callback_type: " + callback_type, 1)
	endIf
endFunction

function StartWalkingToCustomMarker(ObjectReference staticMarker)
	Debug.Trace("AutoWalk: StartWalkingToCustomMarker(): IsInCombat=" + PlayerRef.IsInCombat() + ", CombatState=" + PlayerRef.GetCombatState())
	DstMarker.ForceRefTo(staticMarker)
	StartWalking() 
EndFunction

Function OnPlayerMapMarkerStateChange(bool wasAdded, WorldSpace currentWorldSpace, float posX, float posY, float posZ)
	Debug.Trace("AutoWalk: OnPlayerMapMarkerStateChange()")
	; last destination was a menu-selected. switch to custom marker walking.
	if bContinueWalkingToCustomMarker == false
		bContinueWalkingToCustomMarker = true
		Debug.Trace("AutoWalk: OnPlayerMapMarkerStateChange(): selection type changed to custom marker")
	endif
	; 커스텀 마커로 걷는 도중에 유저가 마커를 다른 곳에 새로 찍었으면 새 마커로 목적지를 바꾼다.
	; (걷는 중에도 Pip-Boy 지도를 열 수 있게 해 주는 모드가 있다.)
	; 이 이벤트는 우리 자신의 SetPlayerMapMarker(스냅)에도 발생하므로 좌표로 유저의 변경만 가려낸다.
	; 마커 삭제(wasAdded=false)는 대상이 아니다. 지금 걷고 있는 목적지로 계속 간다.
	if wasAdded && bWalking && !bRetargetPending && IsWalkingToCustomMarker() && !IsKnownCustomMarkerPos(posX, posY)
		RetargetCustomDestinationWhileWalking()
	endif
EndFunction

; Scene을 시작/재시작하면 안 되는 메뉴가 열려 있는지.
; 메뉴가 열린 채로 SetPlayerAIDriven(true)가 걸리면 그 메뉴를 닫을 수 없게 된다.
; Pip-Boy를 열어도 게임이 멈추지 않게 해 주는 모드(nexus 112136)에서는 지도가 열려 있어도
; Utility.IsInMenuMode()가 false일 수 있으므로 Pip-Boy 메뉴는 따로 확인한다.
bool Function IsMenuBlockingStart()
	return Utility.IsInMenuMode() || UI.IsMenuOpen(PIPBOY_MENU)
EndFunction

; 현재 목적지가 커스텀 마커인지.
bool Function IsWalkingToCustomMarker()
	return CurrentCustomDstMarker != None && DstMarker.GetReference() == CurrentCustomDstMarker
EndFunction

; 걷는 도중 문이 없는 게이트(Autoload Door)가 앞에 있을 때 AWR_JitterMonitor가 부른다(CallFunctionNoWait).
; 걷기를 멈추고(GATEPASS) 플레이어로서 게이트를 넘은 뒤 다시 출발한다.
; 어느 경로로 끝나든 AWR_JitterMonitor.OnGatePassDone()을 불러 모니터의 샘플링을 다시 열어 줘야 한다.
ObjectReference PendingGateRef = None
float fGatePlaceTimeout = 2.0 const     ; 게이트 자리에 옮겨 놓은 뒤 넘어가기를 기다리는 시간(실측 0.2초)
float fGatePassTimeout = 15.0 const     ; Activate한 뒤 넘어가기를 기다리는 시간
Function PassGateWhileWalking(ObjectReference gateRef)
	if gateRef == None || GetState() != "WALKING"
		Debug.Trace("AutoWalk: PassGateWhileWalking(): ignored. gate=" + gateRef + ", state=" + GetState(), 1)
		AWR_JitterMonitor.OnGatePassDone(false)
		return
	endif
	if AWR_JitterMonitor.iFootstepCheckPhase > 0
		; 재시작은 발자국 진단 결과를 오염시키므로 진단을 먼저 중단한다(마커 변경 때와 같은 처리).
		Debug.Notification("AutoWalk: Footstep check postponed.")
		AWR_JitterMonitor.AbortFootstepCheck(false)
	endif
	; 진단 중단 사이에 걷기가 멈췄을 수 있으므로 한 번 더 확인한다.
	if GetState() != "WALKING"
		AWR_JitterMonitor.OnGatePassDone(false)
		return
	endif
	PendingGateRef = gateRef
	CancelTimer(TimerCheckArrival)
	BeginNewWalkGeneration()
	GoToState("GATEPASS")
EndFunction

; GATEPASS에서 Scene이 완전히 멈춘 뒤에 부른다.
Function DoGatePass()
	ObjectReference gateRef = PendingGateRef
	PendingGateRef = None
	ReleasePlayer()
	Cell fromCell = PlayerRef.GetParentCell()
	float startTime = Utility.GetCurrentRealTime()
	string how = "none"
	float waited = 0.0
	if gateRef != None && GetState() == "GATEPASS"
		; 게이트 자리에 옮겨 놓으면 엔진이 평소처럼(플레이어가 걸어 들어갔을 때처럼) 게이트를 작동시킨다.
		how = "place"
		PlayerRef.MoveTo(gateRef)
		while PlayerRef.GetParentCell() == fromCell && waited < fGatePlaceTimeout && GetState() == "GATEPASS"
			Utility.Wait(0.2)
			waited += 0.2
		endWhile
		if PlayerRef.GetParentCell() == fromCell && GetState() == "GATEPASS"
			Debug.Trace("AutoWalk: DoGatePass(): placing the player on the gate did not trigger it. Activating it.", 1)
			how = "activate"
			gateRef.Activate(PlayerRef)
			waited = 0.0
			while PlayerRef.GetParentCell() == fromCell && waited < fGatePassTimeout && GetState() == "GATEPASS"
				Utility.Wait(0.2)
				waited += 0.2
			endWhile
		endif
	endif
	bool passed = PlayerRef.GetParentCell() != fromCell
	Debug.Trace("AutoWalk: DoGatePass(): how=" + how + ", passed=" + passed + ", realTime=" + (Utility.GetCurrentRealTime() - startTime) + "s, cell=" + PlayerRef.GetParentCell() + ", Is3DLoaded=" + PlayerRef.Is3DLoaded() + ", state=" + GetState(), 1)
	AWR_JitterMonitor.OnGatePassDone(passed)
	; 메뉴가 열린 채로 다시 출발하면 SetPlayerAIDriven(true)가 걸려 그 메뉴를 닫을 수 없게 된다.
	while IsMenuBlockingStart()
		Utility.Wait(0.1)
	endWhile
	; 기다리는 사이 사용자가 걷기를 멈췄으면(STOPPING/STOPPED) 다시 출발하지 않는다.
	if GetState() == "GATEPASS"
		GoToState("STARTING")
	endif
EndFunction

; 걷는 도중 Pip-Boy 커스텀 마커가 바뀌었을 때 새 마커로 목적지를 다시 계산하고 Scene을 재시작한다.
; 목적지 마커가 멀리 옮겨지므로 Travel 패키지가 경로를 새로 잡도록 속도 변경 때처럼 RESTARTING을 거친다.
Function RetargetCustomDestinationWhileWalking()
	bRetargetPending = true
	Debug.Trace("AutoWalk: RetargetCustomDestinationWhileWalking(): custom marker changed while walking. gen=" + WalkGeneration + ", state=" + GetState(), 1)
	; 메뉴가 열린 채로 Scene을 재시작하면 SetPlayerAIDriven(true)가 다시 걸리면서 Pip-Boy를 닫을 수 없게 된다.
	; 메뉴가 닫힐 때까지 기다린다. (Utility.Wait()는 메뉴 모드에서 시간이 흐르지 않으므로 닫힌 뒤에 반환된다.)
	while IsMenuBlockingStart()
		Utility.Wait(0.1)
	endWhile
	bRetargetPending = false

	; 기다리는 사이 상황이 바뀌었을 수 있으므로 전부 다시 확인한다.
	string curState = GetState()
	if !bWalking || curState == "STOPPING" || curState == "STOPPED" || !IsWalkingToCustomMarker()
		Debug.Trace("AutoWalk: RetargetCustomDestinationWhileWalking(): no longer walking to a custom marker (state=" + curState + "). Ignoring.", 1)
		return
	endif
	SUP_F4SE:SUPReferenceInfo pipboyMarker = SUP_F4SE.GetPlayerMapMarkerInfo()
	if !pipboyMarker || !pipboyMarker.exists
		Debug.Trace("AutoWalk: RetargetCustomDestinationWhileWalking(): custom marker no longer exists. Keeping current destination.", 1)
		return
	endif
	if IsKnownCustomMarkerPos(pipboyMarker.X, pipboyMarker.Y)
		Debug.Trace("AutoWalk: RetargetCustomDestinationWhileWalking(): marker is back at the current destination. Nothing to do.", 1)
		return
	endif

	Debug.Trace("AutoWalk: RetargetCustomDestinationWhileWalking(): (" + CustomMarkerRawX as Int + ", " + CustomMarkerRawY as Int + ") -> (" + pipboyMarker.X as Int + ", " + pipboyMarker.Y as Int + ")", 1)
	ObjectReference newMarker = GetCustomDstMarker()
	if newMarker == None
		Debug.Trace("AutoWalk: RetargetCustomDestinationWhileWalking(): failed to recalculate destination. Keeping current destination.", 1)
		return
	endif
	CurrentCustomDstMarker = newMarker
	dstName = "Custom Destination"
	DstMarker.ForceRefTo(newMarker)
	Debug.Notification("AutoWalk: Custom marker changed. Heading to the new marker.")
	; 새 목적지 계산이 끝날 때까지(UpdateCustomDestination) 서서 기다리는 것을 막힌 것으로 오인하지 않게 한다.
	AWR_JitterMonitor.HoldIdleCheck(30.0)

	; STARTING/RESTARTING 중이면 Scene이 곧 새 목적지로 시작하므로 재시작을 겹쳐 걸지 않는다.
	if GetState() == "WALKING"
		if AWR_JitterMonitor.iFootstepCheckPhase > 0
			; 재시작은 발자국 진단 결과를 오염시키므로 진단을 먼저 중단한다(Sneak 전환 때와 같은 처리).
			Debug.Trace("AutoWalk: RetargetCustomDestinationWhileWalking(): aborting footstep check before restart.", 1)
			Debug.Notification("AutoWalk: Footstep check postponed.")
			AWR_JitterMonitor.AbortFootstepCheck(false)
		endif
		; 진단 중단 사이에 걷기가 멈췄을 수 있으므로 한 번 더 확인한다.
		if GetState() == "WALKING"
			; 재시작하면 잠깐 멈췄다가 방향을 틀어 다시 출발한다. 그 구간이 지터 감지의 이동 평균에 섞이면
			; "발자국 부족"으로 오탐해서 ResetPathing(1인칭 강제 전환)이 걸리므로(G2 테스트 로그에서 확인)
			; 샘플 이력을 비우고 새로 모으게 한다.
			AWR_JitterMonitor.ResetPositionHistory()
			AWR_JitterMonitor.ResetFootstepCounters()
			BeginNewWalkGeneration()
			GoToState("RESTARTING")
		endif
	endif
EndFunction

event OnControlUp(string _ctl, float _time)
	Debug.Trace("AutoWalk: OnControlUp(): key=" + _ctl + ", time=" + _time, 1)
	if _ctl == "MorsAutoWalkHotkey1"
		if _time < HotkeyHoldTime
			; 짧게 누른 경우에만 표시한다. 길게 누른 뒤 뗀 것은 타이머가 메뉴를 띄워야 하므로 표시하지 않는다.
			bHotkeyUpSeen = true
			CancelTimer(TimerMenuKeyDown)
			if bWalking || MorsAW_Scene.IsPlaying()
				bStopNotification = false
				GoToState("STOPPING")
			else
				if bHotkeyStartBusy
					Debug.Trace("AutoWalk: OnControlUp: previous start is still in progress. Ignoring.", 1)
					return
				endif
				bHotkeyStartBusy = true
				if bContinueWalkingToCustomMarker
					; If a message appears inside GetCustomDstMarker() indicating that the database needs to be rebuilt
					; in this situation (when the user briefly presses to attempt to continue walking to the existing destination),
					; it may confuse the user. Instead, silently revert to normal walking mode.
					if MarkerDBScript.GetDBState() != MarkerDBScript.AWR_DB_STATE_READY()
						Debug.Trace("AutoWalk: OnControlUp: DB not ready. falling back to normal walking.", 1)
						bContinueWalkingToCustomMarker = false
						StartWalking()
						bHotkeyStartBusy = false
						return
					endif
					CurrentCustomDstMarker = GetCustomDstMarker()
					Debug.Trace("AutoWalk: OnControlUp: marker=" + CurrentCustomDstMarker, 1)
					if CurrentCustomDstMarker
						dstName = "Custom Destination"
						StartWalkingToCustomMarker(CurrentCustomDstMarker)
					elseif IsCustomDstMarkerRef(DstMarker.GetReference())
						; 커스텀 목적지를 얻지 못했는데(Pip-Boy 마커를 지움, 지원하지 않는 월드스페이스 등)
						; DstMarker가 아직 이전 커스텀 목적지를 가리키고 있다. 여기서 일반 걷기로 넘어가면
						; 지워진 마커의 예전 위치로 걸어가 버리므로 출발하지 않는다.
						; (안내는 GetCustomDstMarker() 안에서 이미 했다.)
						Debug.Trace("AutoWalk: OnControlUp: no custom destination and last destination was a custom marker. Not starting.", 1)
					else
						bContinueWalkingToCustomMarker = false
						StartWalking()
					endif
				else
					StartWalking()
				endIf
				bHotkeyStartBusy = false
			endif
		endIf
	endIf
endEvent

; 걷기 도중 속도 조절(Forward/Back)이 제약으로 막혔는지 판정한다.
; 과적(또는 다리 절단으로 인한 절뚝거림) 상태에서는 CheckEncumbranceState가 WalkSpeed를
; 0으로 강제하므로 유저가 속도를 바꿀 수 없다. 이 경우 조용히 무시하지 않고 이유를 알려준다.
; 스팸 방지를 위해 SPEED_BLOCKED_NOTIFY_COOLDOWN 동안은 Notification을 반복하지 않는다.
bool function IsSpeedAdjustmentBlocked()
	if AWR_JitterMonitor.IsOverEncumbered()
		float now = Utility.GetCurrentRealTime()
		if now - LastSpeedBlockedNotifyTime >= SPEED_BLOCKED_NOTIFY_COOLDOWN
			LastSpeedBlockedNotifyTime = now
			Debug.Notification("AutoWalk: Overencumbered - walking speed can't be adjusted.")
		endif
		return true
	endif
	return false
endFunction

event OnControlDown(string _ctl)
	if _ctl == "MorsAutoWalkHotkey1"
		; 다른 스크립트 호출(아래 GetReference() 등)로 락이 풀리기 전에 먼저 표시해 둔다.
		; 부하가 클 때 OnControlUp이 그 사이에 끼어들어 CancelTimer()까지 끝낸 뒤 여기서 타이머를 시작하면,
		; 짧게 눌렀는데도 타이머가 발동해 목적지 메뉴가 뜬다(A6 연타 테스트 로그).
		bHotkeyUpSeen = false
	endif
	Debug.Trace("AutoWalk: OnControlDown(): key=" + _ctl, 1)
	if _ctl == "MorsAutoWalkHotkey1"
		if !DstMarker.GetReference()
			Debug.Trace("AutoWalk: OnControlDown(): No destination selected, showing menu.", 1)
			ShowMenu()
		else
			HotkeyDownRealTime = Utility.GetCurrentRealTime()
			if bHotkeyUpSeen
				Debug.Trace("AutoWalk: OnControlDown(): key was already released. Not starting the hold timer.", 1)
			else
				StartTimer(HotkeyHoldTime, TimerMenuKeyDown)
			endif
		endIf
	elseIf _ctl == "MorsAutoWalkJitterMarkHotkey"
		; 디버그용: 사용자가 화면에서 지터를 시각적으로 인지한 순간 누르는 핫키.
		; ExecuteSample()이 놓친(false negative) 케이스를 나중에 로그로 분석하기 위한 용도.
		; 키를 누른 시각은 여기서 바로 남긴다. MarkJitterObserved()는 AWR_JitterMonitor의 스크립트 락을 기다리므로
		; 진동 지터로 발자국 이벤트가 폭주하면 크게 늦게 실행된다. (vibrate_in_elevator_corner.log: 키 입력 14초 뒤에 덤프)
		; t는 AWR_JitterMonitor의 [SAMPLE] t와 같은 시계(Utility.GetCurrentRealTime)다.
		Debug.Trace("AutoWalk: [JITTER-MARK-KEY] t=" + Utility.GetCurrentRealTime() + " gen=" + WalkGeneration + " state=" + GetState(), 1)
		Debug.Notification("AutoWalk: Jitter state marked.")
		AWR_JitterMonitor.MarkJitterObserved()
	else
		if AWR_JitterMonitor.iFootstepCheckPhase > 0 && _ctl == "Sneak" && GetState() != "STOPPING" && GetState() != "STOPPED"
			; Sneak 키까지 막으면 은신 상태로 진단이 겹쳤을 때 은신에서 빠져나올 수 없다.
			; 은신 전환은 허용하되, 진단 결과가 오염되지 않도록 진단을 먼저 중단하고 WalkSpeed를 유저 설정으로 되돌린다.
			; (아래 RESTARTING에서 Scene을 재시작하므로 ResetPathing은 하지 않는다)
			Debug.Trace("AutoWalk: OnControlDown(): Sneak pressed during footstep check. Aborting footstep check.", 1)
			Debug.Notification("AutoWalk: Footstep check postponed.")
			AWR_JitterMonitor.AbortFootstepCheck(false)
		elseif AWR_JitterMonitor.iFootstepCheckPhase > 0
			Debug.Trace("AutoWalk: OnControlDown(): Footstep check in progress, ignoring input.", 1)
			Debug.Notification("AutoWalk: Footstep check in progress, please wait.")
			return
		endIf
		if GetState() == "STOPPING" || GetState() == "STOPPED"
			return
		elseIf _ctl == "Forward"  ; ----- 0: slow,   1: fast,   2: jogging,   3: running
			if IsSpeedAdjustmentBlocked()
				return
			endIf
			if Sneak == 1
				if WalkSpeed != 2
					WalkSpeed = 2
				else
					return
				endIf
			else
				if WalkSpeed < 3
					WalkSpeed = WalkSpeed + 1
				else
					return
				endIf
			endIf
		elseIf _ctl == "Back"     ; ----- 0: slow,   1: fast,   2: jogging,   3: running
			if IsSpeedAdjustmentBlocked()
				return
			endIf
			if Sneak == 1
				if WalkSpeed != 0
					WalkSpeed = 0
				else
					return
				endIf
			else
				if WalkSpeed > 0
					WalkSpeed = WalkSpeed - 1
				else
					return
				endIf
			endIf
		elseIf _ctl == "Sneak"
			if Sneak == 0
				Sneak = 1
				if WalkSpeed > 1
					WalkSpeed = 2
				else
					WalkSpeed = 0
				endIf
			else
				Sneak = 0
			endIf
		else
			return
		endIf
		AWR_JitterMonitor.UpdateWalkSpeed(WalkSpeed)
		BeginNewWalkGeneration()
		GotoState("RESTARTING")
	endIf
endEvent

function OnCombatClearWaitResult(int resultCode)
    if resultCode == ThreatDetectorScript.AWR_WAIT_OK()
        ; resume autowalk
		; 단축키를 누른 뒤 여기까지 오는 사이(로드 직후 MarkerDB 작업 등으로 수 초 걸릴 수 있음)에 Pip-Boy를 열면
		; 메뉴가 열린 채로 PrepareForWalking() -> ResetPathing()의 SetPlayerAIDriven(true)가 실행되어
		; Pip-Boy를 닫을 수 없게 된다. 메뉴가 닫힐 때까지 출발을 미룬다.
		; (Utility.Wait()는 메뉴 모드에서 시간이 흐르지 않으므로 메뉴가 닫힌 뒤에 반환된다.)
		if IsMenuBlockingStart()
			Debug.Trace("AutoWalk: OnCombatClearWaitResult(): In menu mode. Waiting for menu to close before starting...", 1)
			while IsMenuBlockingStart()
				Utility.Wait(0.1)
			endWhile
			Debug.Trace("AutoWalk: OnCombatClearWaitResult(): Menu closed. state=" + GetState(), 1)
		endif
		; 전투 정리 대기 중에 NPC가 말을 걸어 대화가 시작됐으면 출발하지 않는다.
		; (대화 중에 SetPlayerAIDriven(true)로 Travel 패키지를 걸면 대화가 끊기거나 플레이어가 대화 상대를 두고 걸어가 버린다.)
		if IsPlayerInDialogue()
			Debug.Trace("AutoWalk: OnCombatClearWaitResult(): Player is in dialogue. Not starting.", 1)
			Debug.Notification("AutoWalk: Can't start walking during a conversation.")
			return
		endif
		; 단축키를 누른 뒤 여기까지 오는 사이에 Pip-Boy 커스텀 마커가 바뀌었으면 새 마커로 목적지를 다시 계산한다.
		; (마커가 지워졌으면 출발을 취소한다.)
		if !RevalidateCustomDestination()
			return
		endif
		if DstMarker.GetReference()
			Debug.Notification("Walking to "+ dstName)
			bStopNotification = true
			Debug.Trace("AutoWalk: OnCombatClearWaitResult(): Before calling CleanupCustomEventSubscriptions()", 1)
			CleanupCustomEventSubscriptions()
			RegisterForCustomEvent(Self, "SceneStopped")
			RegisterForRemoteEvent(MorsAW_Scene, "OnBegin")
			RegisterForRemoteEvent(MorsAW_Scene, "OnEnd")
			RegisterForCustomEvent(AWR_JitterMonitor, "MonitoringStopped")
			bDialogueDuringStart = false
			RegisterForMenuOpenCloseEvent(DIALOGUE_MENU)
			if MorsAW_Scene.IsPlaying()
				Debug.Trace("AutoWalk: OnCombatClearWaitResult(): RESTARTING", 1)
				BeginNewWalkGeneration()
				GoToState("RESTARTING")
			else
				Debug.Trace("AutoWalk: OnCombatClearWaitResult(): STARTING", 1)
				StopReason = ""
				AWR_JitterMonitor.PrepareForWalking()
				; PrepareForWalking()은 의자에서 일어나기/무기 집어넣기 등으로 수 초 걸릴 수 있다.
				; 그 사이 대화가 시작됐으면(bWalking=false라 TryStopForDialogue가 막지 못함) 출발을 취소한다.
				if bDialogueDuringStart || IsPlayerInDialogue()
					Debug.Trace("AutoWalk: OnCombatClearWaitResult(): Conversation started during PrepareForWalking(). Cancelling start.", 1)
					AWR_JitterMonitor.CleanupAfterWalking()
					ReleasePlayer()
					CleanupCustomEventSubscriptions()
					Debug.Notification("AutoWalk: Walking cancelled: someone is talking to you.")
					return
				endif
				BeginNewWalkGeneration()
				GoToState("STARTING")
			endIf
		endif
		return
    elseif resultCode == ThreatDetectorScript.AWR_WAIT_TIMEOUT()
    else ; AWR_WAIT_INTERRUPTED
    endif
	Debug.MessageBox("AutoWalk\n\nPlayer is in combat!\nClear all threats,\nsneak until enemies calm down,\nor move to a safe location before starting.")
	Debug.Trace("AutoWalk: OnCombatClearWaitResult(): Combat State is not clear or resumed, not starting walking.", 1)
endfunction

Event Mors:AWR_JitterMonitor.MonitoringStopped(AWR_JitterMonitor _sender, Var[] _args)
	Debug.Trace("AutoWalk: MonitoringStopped(): Stopping AutoWalk due to navigation failure.", 1)
	if IsWalking()
		StopReason = "Walking stopped due to navigation failure."
		GoToState("STOPPING")
	endif
EndEvent

; Begin AutoWalk after checking combat state and clearing possible lingering combat state.
bool function StartWalking()
	Debug.Trace("AutoWalk: StartWalking(): Before calling CleanupCustomEventSubscriptions()", 1)
	CleanupCustomEventSubscriptions()
	if DstMarker.GetReference() == none
		Debug.Notification("AutoWalk: No destination selected! Cannot start walking.")
		return false
	endif
	if bCaptive
		Debug.Trace("AutoWalk: Walking in No Aggro mode...", 1)
		; No Aggro는 전투 정리 대기를 생략하므로, 이미 전투 중(CombatState=1)이면
		; Travel 패키지가 배치되지 못해 Scene이 즉시 끝나버린다.
		; Captive faction을 먼저 적용하고 현재 전투를 강제 해소한 뒤 출발한다.
		Captive.ForceRefTo(PlayerRef)
		PlayerRef.StopCombat()
		OnCombatClearWaitResult(ThreatDetectorScript.AWR_WAIT_OK())
		return true
	elseif(ThreatDetectorScript.BeginCombatClearWait(self as Quest, "OnCombatClearWaitResult")) == false
		; if already waiting stop existing wait
		Debug.Notification("AutoWalk: Previous walking attempt cancelled.")
		ThreatDetectorScript.CancelCombatClearWait()
		return false
	endif

	return true
endFunction

function ReservePlayer()
	Traveler.ForceRefTo(PlayerRef)
	if bCaptive
		Captive.ForceRefTo(PlayerRef)
	endIf
	if bInvincible
		PlayerRef.SetGhost(true)
	endIf
	RegisterForControl("Forward")
	RegisterForControl("Back")
	RegisterForControl("Sneak")
	if Sneak == 1 && !PlayerRef.IsSneaking()
		PlayerRef.StartSneaking()
	elseIf Sneak == 0 && PlayerRef.IsSneaking()
		PlayerRef.StartSneaking()
	endIf
	Game.SetPlayerAIDriven(true)
	PlayerRef.EvaluatePackage()
endFunction

function ReleasePlayer()
	Traveler.Clear()
	Captive.Clear()
	PlayerRef.SetGhost(false)
	UnregisterForControl("Forward")
	UnregisterForControl("Back")
	UnregisterForControl("Sneak")
	
	Game.SetPlayerAIDriven(false)
	PlayerRef.EvaluatePackage()
	; 대화 중에 IdleStop을 재생하면 대화 애니메이션/카메라가 끊길 수 있으므로 건너뛴다.
	if !IsPlayerInDialogue()
		PlayerRef.PlayIdle(IdleStop)
	endif
endFunction

;-- NPC 대화 처리 ----------------------------------
; 걷는 도중 NPC가 말을 걸어(Force Greet 등) 대화 메뉴가 열리면 걷기를 정지한다. 재개는 단축키로 수동.
; 지나가며 하는 인사말(Hello)처럼 DialogueMenu가 열리지 않는 대사는 대상이 아니다.
; 메뉴 이벤트 등록은 OnCombatClearWaitResult()에서 걷기를 시작할 때 하고 CleanupCustomEventSubscriptions()에서 해제한다.
bool function IsPlayerInDialogue()
	return UI.IsMenuOpen(DIALOGUE_MENU)
endFunction

; 대화 때문에 정지를 시작했으면 true. 정지 사유는 MessageBox 대신 Notification으로 알린다
; (대화 도중 MessageBox가 뜨면 대화 진행을 가린다).
bool function TryStopForDialogue()
	if !IsPlayerInDialogue()
		return false
	endif
	if !bWalking || GetState() == "STOPPING" || GetState() == "STOPPED"
		return false
	endif
	Debug.Trace("AutoWalk: TryStopForDialogue(): Conversation started while walking. state=" + GetState() + ", gen=" + WalkGeneration, 1)
	StopReason = "Walking stopped: someone is talking to you."
	bStopNotification = false
	GoToState("STOPPING")
	return true
endFunction

Event OnMenuOpenCloseEvent(string asMenuName, bool abOpening)
	if asMenuName == DIALOGUE_MENU && abOpening
		bDialogueDuringStart = true
		TryStopForDialogue()
	endif
EndEvent

function CheckCombatStateAndStop(bool hint)
	; NPC 대화로 Scene이 끝난 경우(메뉴 이벤트보다 SceneStopped가 먼저 도착할 수 있음)
	; 전투로 오인해 DANGER 메시지를 띄우지 않고 대화 정지로 처리한다.
	if TryStopForDialogue()
		return
	endif
	; No Aggro(Captive) 모드에서는 faction 설정으로 공격이 차단되므로
	; 전투 감지로 인한 중단을 건너뛴다. (초기 버전의 락업 방지 테스트를 위함)
	if bCaptive
		Debug.Trace("AutoWalk: CheckCombatStateAndStop(): not going to stop because user selected 'No Aggro' mode", 1)
		return
	endif
	Debug.Trace("AutoWalk: CheckCombatStateAndStop(): bCombatWarning=" + bCombatWarning + ", bWalking=" + bWalking + ", state=" + GetState(), 1)
	If bCombatWarning && bWalking && GetState() != "STOPPING"
		float threat = GardenOfEden2.GetCurrentCombatThreatLevel(PlayerRef)
		Debug.Trace("AutoWalk: CheckCombatStateAndStop(): hint=" + hint +", bPlayerInCombat=" + bPlayerInCombat +", combatState=" + PlayerRef.GetCombatState() + ", inCombat=" + PlayerRef.IsInCombat() + ", State=" + GetState() + ", threat=" + threat, 1)
		If hint || threat > -1.0 || bPlayerInCombat
			bStopNotification = False
			Debug.MessageBox("!!! DANGER !!!\nYou entered combat.\nGet ready to defend yourself!")
		endif
		GoToState("STOPPING")
	EndIf
EndFunction

event actor.OnCombatStateChanged(actor _actor, actor _target, int _state)
	if _actor == PlayerRef
		bPlayerInCombat = (_state == 1)
		if _state == 0
		elseIf _state == 1
			if bCombatWarning
				Debug.trace("AutoWalk: OnCombatStateChanged: state=" + _state, 1)
				CheckCombatStateAndStop(True)
			endif
		elseIf _state == 2
		endIf
	endIf
endEvent

event OnBeginState(string _oldState)
endEvent
event OnEndState(string _newState)
endEvent
event scene.OnBegin(scene _scene)
	Debug.Notification("AutoWalk: scene.OnBegin")
endEvent
event scene.OnEnd(scene _scene)
	Debug.Notification("AutoWalk: scene.OnEnd")
endEvent
event Mors:AutoWalk.SceneStopped(Mors:AutoWalk _sender, Var[] _args)
	Debug.Notification("AutoWalk: SceneStopped[" + GetState() + "]")
endEvent

; scene.OnEnd() 핸들러들은 이 함수를 통해서만 SceneStopped 커스텀 이벤트를 보낸다.
; 보내는 시점의 WalkGeneration을 args[0]에 실어서, 나중에 이벤트가 실제로 처리될 때
; 그 사이 재시작이 한 번 더 일어났는지 판별할 수 있게 한다.
function SendSceneStoppedEvent()
	var[] args = new var[1]
	args[0] = WalkGeneration
	Debug.Trace("AutoWalk: SendSceneStoppedEvent(): tagging with generation=" + WalkGeneration, 1)
	SendCustomEvent("SceneStopped", args)
endFunction

; STARTING으로 향하는 모든 경로(최초 시작이든, RESTARTING을 거치든)에서 반드시 이 함수를 먼저 호출한다.
; 여기서 WalkGeneration을 증가시키고 bWalkingReady를 내려서, 그 뒤에 도착하는 낡은/때이른
; SceneStopped 이벤트를 걸러낼 수 있는 기준점을 만든다.
function BeginNewWalkGeneration()
	WalkGeneration += 1
	bWalkingReady = false
	; 모니터 로그(t=... gen=...)를 걷기 세대별로 묶어 분석할 수 있도록 전달한다.
	AWR_JitterMonitor.iWalkGeneration = WalkGeneration
	Debug.Trace("AutoWalk: BeginNewWalkGeneration(): generation=" + WalkGeneration, 1)
endFunction

; 이벤트가 현재 재시작 사이클보다 낡았는지(그 사이 재시작이 한 번 더 일어남) 확인한다.
; RESTARTING/STARTING/STOPPING 등 어느 상태에서든 공통으로 쓸 수 있다.
bool function IsStaleGeneration(Var[] _args)
	int evtGen = -1
	if _args && _args.Length > 0
		evtGen = _args[0] as int
	endIf
	if evtGen != WalkGeneration
		Debug.Trace("AutoWalk: IsStaleGeneration(): stale (evtGen=" + evtGen + ", current=" + WalkGeneration + ")", 1)
		return true
	endIf
	return false
endFunction

; WALKING.SceneStopped 전용: 세대까지 맞아도 WALKING.OnBeginState()가 아직 안 끝났으면
; (DstMarker 등이 아직 안정화되지 않았을 수 있으므로) 때이른 이벤트로 보고 무시해야 한다.
bool function IsStaleOrPrematureWalkingEvent(Var[] _args)
	if IsStaleGeneration(_args)
		return true
	endIf
	if !bWalkingReady
		Debug.Trace("AutoWalk: IsStaleOrPrematureWalkingEvent(): premature (WALKING not ready yet, gen=" + WalkGeneration + ")", 1)
		return true
	endIf
	return false
endFunction

event OnTimer(int _timer)
	if _timer == TimerMenuKeyDown
		float heldRealTime = Utility.GetCurrentRealTime() - HotkeyDownRealTime
		if bHotkeyUpSeen
			; 키는 이미 뗐는데 타이머가 남아 있었다(OnControlDown/OnControlUp 경합). 길게 누른 것이 아니다.
			Debug.Trace("AutoWalk: OnTimer: TimerMenuKeyDown fired after key-up. Ignoring.", 1)
		elseif heldRealTime > HotkeyHoldTime + HOTKEY_TIMER_STALL_MARGIN
			; 키를 뗀 이벤트가 오지 않았고, 타이머가 실제 시간으로는 한참 늦게 발동했다.
			; = 누른 직후 메뉴(Pip-Boy 등)가 열려 키 뗌이 먹히고 타이머가 멈춰 있었다.
			; 길게 누른 것이 아니므로 목적지 메뉴를 띄우지 않고 짧게 누른 것으로 처리한다.
			Debug.Trace("AutoWalk: OnTimer: TimerMenuKeyDown stalled by a menu (" + heldRealTime + "s, no key-up). Treating as a tap.", 1)
			OnControlUp("MorsAutoWalkHotkey1", 0.0)
		else
			Debug.Trace("AutoWalk: OnTimer: TimerMenuKeyDown triggered, showing menu.", 1)
			ShowMenu()
		endif
	elseif _timer == TimerCheckArrival
		ObjectReference _dst = CurrentCustomDstMarker
		if _dst == None
			_dst = DstMarker.GetReference()
		endIf
		float dist = 9999.0
		if _dst
			dist = SUP_F4SE.GetDistanceBetweenPoints(_dst.X, PlayerRef.x, _dst.Y, PlayerRef.y, 0, 0 )
		endIf
		if NearArrival == 1 && !MarkerDBScript.IsCurrentDestinationInPlayerSpace()
			; 로컬 목적지가 아직 다른 공간(문/게이트 너머)에 있다. 좌표끼리 잰 거리는 의미가 없으므로 도착 판정을 하지 않는다.
			dist = 9999.0
		endif
		Debug.Trace("AutoWalk: OnTimer: early stop timer: dist=" + dist +", bWalking=" + bWalking, 1)
		; 커스텀 마커 목적지가 플레이어 로드 셀 범위(약 2셀 이내)에 들어오면
		; RayCast로 정확한 지상 Z를 재측정해 목적지 Z를 보정한다.
		; (출발 시점에 원격이라 navmesh로 실패했던 navmesh hole 목적지가
		;   셀이 로드된 지금은 정확한 Z를 얻을 수 있다.)
		if bWalking && CurrentCustomDstMarker && dist <= 8192.0
			MarkerDBScript.ReRequestGroundZ()
		endif
		bool nearStalled = false
		if NearArrival == 1 && bWalking && dist <= NEAR_STALL_MAX_DISTANCE && LastArrivalCheckDist >= 0.0 && Math.Abs(dist - LastArrivalCheckDist) < NEAR_STALL_TOLERANCE
			ArrivalStallCount += 1
			nearStalled = ArrivalStallCount >= NEAR_STALL_TICKS
		else
			ArrivalStallCount = 0
		endif
		LastArrivalCheckDist = dist
		if nearStalled
			Debug.Trace("AutoWalk: OnTimer: cannot get closer than " + dist + " to the destination. Treating as arrived.", 1)
		endif
		if dist <= GetArrivalDistance() || nearStalled
			CancelTimer(TimerCheckArrival)
			MorsAW_Scene.Stop()
		elseif bWalking
			if dist < 5000.0
				arrivalCheckInterval = 1.0
			else
				arrivalCheckInterval = 3.0
			endif
			StartTimer(arrivalCheckInterval, TimerCheckArrival)
		endif

	elseif _timer == TimerStoppingWatchdog
		; STOPPING에서 MorsAW_Scene.Stop() 이후 scene.OnEnd/SceneStopped가 끝내 오지 않아
		; 플레이어가 ReservePlayer 상태로 락업되는 것을 막는 안전망.
		; 정상 도착 시에는 STOPPING.SceneStopped가 이 타이머를 취소한다.
		if GetState() == "STOPPING"
			Debug.Trace("AutoWalk: OnTimer: STOPPING watchdog fired after " + StoppingWatchdogTimeout + "s without SceneStopped. Scene.IsPlaying=" + MorsAW_Scene.IsPlaying() + ". Forcing player release.", 1)
			Debug.Notification("AutoWalk: DEBUG: STOPPING watchdog - forcing player release.")
			if MorsAW_Scene.IsPlaying()
				MorsAW_Scene.Stop()
			endif
			ReleasePlayer()
			GoToState("STOPPED")
		else
			Debug.Trace("AutoWalk: OnTimer: STOPPING watchdog fired but state is " + GetState() + ". Ignoring.", 1)
		endif
	else
		Debug.Trace("AutoWalk: OnTimer: Unknown timer ID=" + _timer, 1)
	endIf
endEvent

bool Function IsWalking()
	return bWalking
EndFunction

Function ResetFootstepDetection()
	if AWR_JitterMonitor.iFootstepCheckPhase > 0
		Debug.Notification("AutoWalk: Cannot reset — footstep check is currently in progress.")
		return
	endif
	AWR_JitterMonitor.ResetFootstepCheckResults()
	Debug.Notification("AutoWalk: Footstep check data cleared. A fresh check will run on your next walk.")
EndFunction

;/ ----- STARTING ------------------------------------------------------------------------------------------------ STARTING ----- /;
state STARTING
	event OnBeginState(string _oldState)
		bWalking = True
		Debug.Trace("AutoWalk: OnBeginState(STARTING)", 1)
		; Scene이 패키지를 고르기 전에 정해 둔다. (목적지가 바뀌어 RESTARTING을 거쳐 올 때도 여기서 다시 정해진다.)
		UpdateNearArrival()
		if !MorsAW_Scene.IsPlaying()
			Debug.Trace("AutoWalk: OnBeginState(STARTING): Scene is not playing, calling MorsAW_Scene.Start()...", 1)
			MorsAW_Scene.Start()
		else
			ReservePlayer()
			Debug.Trace("AutoWalk: OnBeginState(STARTING): Scene is already playing, skipping MorsAW_Scene.Start().", 1)
			GoToState("WALKING")
		endIf
	endEvent
	event scene.OnBegin(scene _scene)
		Debug.Trace("AutoWalk: scene.OnBegin(STARTING)", 1)
		ReservePlayer()
		GoToState("WALKING")
	endEvent
	event scene.OnEnd(Scene _scene)
		Debug.trace("AutoWalk: scene.OnEnd(STARTING)", 1)
		SendSceneStoppedEvent()
	endEvent
	event Mors:AutoWalk.SceneStopped(Mors:AutoWalk _sender, Var[] _args)
		if IsStaleGeneration(_args)
			Debug.trace("AutoWalk: SceneStopped(STARTING): Ignoring stale event.", 1)
			Debug.Notification("AutoWalk: SceneStopped(STARTING): Ignoring stale event.")
			return
		endIf
		; Scene stopped immediately, and we need to clean up to avoid player locking up.
		Debug.trace("AutoWalk: SceneStopped(STARTING): Calling CheckCombatStateAndStop(True)...", 1)
		CheckCombatStateAndStop(True)
	endEvent
endState

;/ ----- RESTARTING -------------------------------------------------------------------------------------------- RESTARTING ----- /;
state RESTARTING
  event OnBeginState(string _oldState)
		Debug.trace("AutoWalk: OnBeginState(RESTARTING): IsPlaying=" + MorsAW_Scene.IsPlaying(), 1)
		if MorsAW_Scene.IsPlaying()
			MorsAW_Scene.Stop()
		else
			ReleasePlayer()
			GoToState("STARTING")
		endIf
	endEvent
	event scene.OnEnd(scene _scene)
		Debug.trace("AutoWalk: scene.OnEnd(RESTARTING)", 1)
		SendSceneStoppedEvent()
	endEvent
	; NOTE: We must rely on custom event SceneStopped send from within the OnEnd handler to introduce additional delay without using a timer. The delay is needed for the Scene to have time to stop completely before we use Scene.IsPlaying() which would otherwise still return True!
	event Mors:AutoWalk.SceneStopped(Mors:AutoWalk _sender, Var[] _args)
		if IsStaleGeneration(_args)
			Debug.trace("AutoWalk: SceneStopped(RESTARTING): Ignoring stale event.", 1)
			Debug.Notification("AutoWalk: SceneStopped(RESTARTING): Ignoring stale event.")
			return
		endIf
		Debug.trace("AutoWalk: SceneStopped(RESTARTING)", 1)
		ReleasePlayer()
		GoToState("STARTING")
	endEvent
endState

;/ ----- GATEPASS ------------------------------------------------------------------------------------------------ GATEPASS ----- /;
; 문이 없는 게이트(Autoload Door)를 넘는 동안의 상태. RESTARTING처럼 Scene을 멈췄다가 STARTING으로 돌아가는데,
; 그 사이에 평범한 플레이어로서 게이트를 넘는다. (AWR_JitterMonitor._PassAutoloadDoor()의 주석 참조.)
state GATEPASS
	event OnBeginState(string _oldState)
		Debug.trace("AutoWalk: OnBeginState(GATEPASS): IsPlaying=" + MorsAW_Scene.IsPlaying() + ", gate=" + PendingGateRef, 1)
		if MorsAW_Scene.IsPlaying()
			MorsAW_Scene.Stop()
		else
			DoGatePass()
		endIf
	endEvent
	event scene.OnEnd(scene _scene)
		Debug.trace("AutoWalk: scene.OnEnd(GATEPASS)", 1)
		SendSceneStoppedEvent()
	endEvent
	event Mors:AutoWalk.SceneStopped(Mors:AutoWalk _sender, Var[] _args)
		if IsStaleGeneration(_args)
			Debug.trace("AutoWalk: SceneStopped(GATEPASS): Ignoring stale event.", 1)
			return
		endIf
		Debug.trace("AutoWalk: SceneStopped(GATEPASS)", 1)
		DoGatePass()
	endEvent
endState

;/ ----- WALKING -------------------------------------------------------------------------------------------------- WALKING ----- /;
state WALKING
	Event OnBeginState(string _oldState)
		Debug.Notification("Walking to " + dstName)
		ObjectReference obj = DstMarker.GetReference()
		Debug.Trace("AutoWalk: OnBeginState(WALKING): Walking to "+ dstName +"(" + obj.GetCurrentLocation() + "," + obj +")" + "(" + obj.X as Int+ ", " + obj.Y as Int +", " + obj.Z as Int+ ")", 1)
		; WALKING 진입 시 필요한 초기화가 다 끝난 시점에만 ready를 True로 올린다.
		; 이 줄 이전에 도착하는 SceneStopped 이벤트는 IsStaleOrPrematureWalkingEvent()에서 걸러진다.
		bWalkingReady = true
		; 걸음이 정상적으로 시작되었으므로 출발 실패 재시도 카운터를 초기화한다.
		; (속도 변경 등으로 RESTARTING을 반복하더라도 카운터가 누적되지 않게 하여
		;  계속 walking 중인데도 giving up으로 잘못 멈추는 것을 방지한다.)
		iSceneStartRetry = 0
		; 목적지 Z 보정용 도착 타이머를 유일하게 확정되는 시점인 여기서 건다.
		; (UpdateCustomDestination 이벤트가 bWalking=true 이전에 도착하면 line 860의
		;  if bWalking 가드 때문에 타이머가 잡히지 않아 ReRequestGroundZ()가 영영
		;  불리지 않는 문제를 방지한다.)
		CancelTimer(TimerCheckArrival)
		StartTimer(arrivalCheckInterval, TimerCheckArrival)
	EndEvent

	; WALKING 상태에서는 scene.OnBegin 이벤트가 발생하지 않음.
	; event scene.OnBegin(scene _scene)
	; 	Debug.Trace("AutoWalk: scene.OnBegin(WALKING)", 1)
	; endEvent

	event scene.OnEnd(scene _scene)
		Debug.trace("AutoWalk: scene.OnEnd(WALKING)", 1)
		GoToState("STOPPING")
		SendSceneStoppedEvent()
	endEvent

	Event Mors:AutoWalk.SceneStopped(Mors:AutoWalk _sender, Var[] _args)
		if IsStaleGeneration(_args)
			; 이전 세대 이벤트: 그 사이 재시작이 이미 진행 중이므로 무시해도 안전하다.
			Debug.trace("AutoWalk: SceneStopped(WALKING): stale event. Ignoring.", 1)
			return
		endIf
		if !bWalkingReady
			; WALKING.OnBeginState()가 끝나기 전에 도착한 때이른 이벤트.
			if MorsAW_Scene.IsPlaying()
				; Scene은 정상 재생 중이다(그저 전달 순서가 빨랐을 뿐). 무시.
				Debug.trace("AutoWalk: SceneStopped(WALKING): premature but scene still playing. Ignoring.", 1)
				return
			endIf
			; Scene이 출발 직후 실제로 죽었다(예: No Aggro 중 전투로 Travel 패키지 배치 실패).
			; 여기서 멍하니 return하면 플레이어가 ReservePlayer() 상태로 남아 락업된다.
			; 전투를 재차 해소하고 STARTING부터 다시 시도한다. 시도 횟수를 초과하면
			; STOPPING으로 정리해 ReleasePlayer()까지 반드시 수행한다.
			if iSceneStartRetry < iMaxSceneStartRetry
				iSceneStartRetry += 1
				Debug.trace("AutoWalk: SceneStopped(WALKING): scene died at start, retrying (" + iSceneStartRetry + "/" + iMaxSceneStartRetry + ").", 1)
				PlayerRef.StopCombat()
				PlayerRef.StopCombatAlarm()
				PlayerRef.EvaluatePackage()
				BeginNewWalkGeneration()
				GoToState("STARTING")
			else
				Debug.trace("AutoWalk: SceneStopped(WALKING): scene died at start, giving up after " + iSceneStartRetry + " retries. CombatState=" + PlayerRef.GetCombatState() + ", IsInCombat=" + PlayerRef.IsInCombat() + ".", 1)
				if PlayerRef.IsInCombat()
					; OnCombatStateChange 이벤트보다 Scene이 먼저 멈출 수 있다. 그런데 씬만 멈추고 이벤트가 아예 안올 수도 있나?
					; CheckCombatStateAndStop(True)
					Debug.Notification("AutoWalk: DEBUG: combat state change without OnCombatStateChanged event.")
				endif
				GoToState("STOPPING")
			endIf
			return
		endIf
		; If distance to destination is far enough but scene is stopped without OnCombatStateChanged event or user pressing the hotkey, 
		; then there must be some threat only the scene can detect.
		; To avoid locking up the player, we need to ReleasePlayer by switching state to STOPPING.
		ObjectReference _dst = CurrentCustomDstMarker
		if _dst == None
			_dst = DstMarker.GetReference()
		endIf
		float dist = 9000.0
		if _dst
			dist = SUP_F4SE.GetDistanceBetweenPoints(_dst.X, PlayerRef.x, _dst.Y, PlayerRef.y, 0, 0 )
		endIf
		bool hint = dist > 5000.0 && !bCaptive
		Debug.trace("AutoWalk: SceneStopped(WALKING): Calling CheckCombatStateAndStop(" + hint + ")...", 1)
		CheckCombatStateAndStop(hint)
		AWR_JitterMonitor.CleanupAfterWalking()
	EndEvent
endState

;/ ----- STOPPING ------------------------------------------------------------------------------------------------ STOPPING ----- /;
state STOPPING
	event OnBeginState(string _oldState)
	Debug.trace("AutoWalk: OnBeginState(STOPPING)", 1)
	Debug.trace("AutoWalk: OnBeginState(STOPPING): Canceling Timer...", 1)
	CancelTimer(TimerCheckArrival)
	CancelTimer(TimerStoppingWatchdog)
	ThreatDetectorScript.CancelCombatClearWait()
	
	AWR_JitterMonitor.CleanupAfterWalking()

	if MorsAW_Scene.IsPlaying()
		Debug.trace("AutoWalk: OnBeginState(STOPPING): Calling MorsAW_Scene.Stop()...", 1)
			MorsAW_Scene.Stop()
			; scene.OnEnd/SceneStopped가 끝내 오지 않는 경우 플레이어 락업을 막는 워치독.
			StartTimer(StoppingWatchdogTimeout, TimerStoppingWatchdog)
		else
		Debug.trace("AutoWalk: OnBeginState(STOPPING): Changing state to STOPPED...", 1)
			ReleasePlayer()
			GoToState("STOPPED")
		endIf
	endEvent
	event scene.OnEnd(scene _scene)
		Debug.trace("AutoWalk: OnEnd(STOPPING)", 1)
		SendCustomEvent("SceneStopped")
	endEvent
	; NOTE: We must rely on custom event SceneStopped send from within the OnEnd handler to introduce additional delay without using a timer. The delay is needed for the Scene to have time to stop completely before we use Scene.IsPlaying() which would otherwise still return True!
	event Mors:AutoWalk.SceneStopped(Mors:AutoWalk _sender, Var[] _args)
		Debug.trace("AutoWalk: SceneStopped(STOPPING)", 1)
		CancelTimer(TimerStoppingWatchdog)
		ReleasePlayer()
		GoToState("STOPPED")
	endEvent
endState

;/ ----- STOPPED -------------------------------------------------------------------------------------------------- STOPPED ----- /;
state STOPPED
	event OnBeginState(string _oldState)
		bWalking = False
		if StopReason == ""
			StopReason = "You stopped walking"
		endif
		if bStopNotification && bStopMessageBox
			Debug.MessageBox(StopReason)
		else
			Debug.Notification(StopReason)
		endIf
		Debug.trace("AutoWalk: OnBeginState(STOPPED): Player Position: " + "(" + PlayerRef.x + ", " + PlayerRef.y +", " + PlayerRef.z + "), world space: " + PlayerRef.GetCurrentLocation(), 1)
		CleanupCustomEventSubscriptions()

		StopReason = ""
		; 모든 애니메이션에 대해 체크를 했으나 발자국 이벤트가 지원되지 않는 경우 MCM에서 재시도 버튼을 눌러보라고 안내한다.
		if AWR_JitterMonitor.bUseAnimationFootstepCheck
			bool bNotifiedFootstepCheckNotSupported = SUP_F4SE.ModLocalDataGetInt("Mors:AutoWalk", "bNotifiedFootstepCheckNotSupported") as bool
			if bNotifiedFootstepCheckNotSupported == false
				bNotifiedFootstepCheckNotSupported = True
				SUP_F4SE.ModLocalDataSetInt("Mors:AutoWalk", "bNotifiedFootstepCheckNotSupported", 1)
				if  AWR_JitterMonitor.AreAllFootstepChecksDone() && \
					( !AWR_JitterMonitor.IsFootstepSupported(0) || \
					!AWR_JitterMonitor.IsFootstepSupported(1) || \
					!AWR_JitterMonitor.IsFootstepSupported(2) || \
					!AWR_JitterMonitor.IsFootstepSupported(3) )
					Debug.MessageBox("AutoWalk\n\nYour current animation set does not support footstep detection.\n" + \
									"Please disable \"Use Animation Footstep Check\" in the MCM, or use \"Reset Footstep Detection\" to run a fresh check.")
				endif
			endif
		endif
	endEvent
endState

;-- Custom Marker ----------------------------------

function CleanupCustomEventSubscriptions()
	UnregisterForCustomEvent(Self, "SceneStopped")
	UnregisterForCustomEvent(AWR_JitterMonitor, "MonitoringStopped")
	UnregisterForMenuOpenCloseEvent(DIALOGUE_MENU)
; NOTE: MarkerDBScript의 UpdateCustomDestination 등록은 해제하지 않는다.
; 커스텀 목적지 Z는 비동기 보정(CalibrateCustomDestinationMarker)이 끝난 뒤에 정확한 지상 Z로 갱신된다.
; 여기서 해제하면 마커 Z가 최신값으로 반영되지 않아 목적지가 지표면에 묻힌 채 남는다.
endFunction

ObjectReference Function GetCustomDstMarker()
	if MarkerDBScript.GetDBState() == MarkerDBScript.AWR_DB_STATE_NOT_READY()
		Debug.MessageBox("AutoWalk\n\nWalking to Custom Destination requires Map Marker Database.\nYou can start building it in MCM.")
		return None
	elseif MarkerDBScript.GetDBState() == MarkerDBScript.AWR_DB_STATE_BUILDING()
		Debug.MessageBox("AutoWalk\n\nMap Marker Database is currently building.\nPlease wait until it is finished.")
		return None
	endif
	UnregisterForCustomEvent(MarkerDBScript, "UpdateCustomDestination")
	RegisterForCustomEvent(MarkerDBScript, "UpdateCustomDestination")
	SUP_F4SE:SUPReferenceInfo pipboyMarker = SUP_F4SE.GetPlayerMapMarkerInfo()
	ObjectReference marker = MarkerDBScript.GetCustomDestinationMarkerAsync()
	if marker && pipboyMarker && pipboyMarker.exists
		CustomMarkerRawX = pipboyMarker.X
		CustomMarkerRawY = pipboyMarker.Y
		CustomMarkerSnapX = pipboyMarker.X
		CustomMarkerSnapY = pipboyMarker.Y
		bCustomMarkerPosValid = true
	else
		bCustomMarkerPosValid = false
	endif
	return marker
EndFunction

; 목적지에 따라 어느 Travel 패키지 묶음을 쓸지 정한다(NearArrival).
; 기존 패키지는 목적지 1024 유닛 안에 들어오면 조건(GetDistance > 1024)이 깨져 Scene이 끝난다. 실외 맵 마커는
; 그 정도면 충분하지만, 실내는 방이 그보다 작아서 출발하자마자 끝나거나 목적지 한참 앞에서 멈춘다
; (2026-12-13 로그: 실내 걷기가 329~776 유닛 앞에서 종료, 1024 안에서 출발하면 즉시 종료).
; 그래서 로컬 마커(실내/마커 DB가 없는 월드스페이스)일 때만 128 유닛짜리 패키지를 쓴다.
Function UpdateNearArrival()
	if MarkerDBScript.IsLocalCustomDstMarker(DstMarker.GetReference())
		NearArrival = 1
	else
		NearArrival = 0
	endif
	LastArrivalCheckDist = -1.0
	ArrivalStallCount = 0
	Debug.Trace("AutoWalk: UpdateNearArrival(): NearArrival=" + NearArrival, 1)
EndFunction

; 도착으로 보고 Scene을 멈추는 거리(TimerCheckArrival). 패키지가 끝나는 거리보다 조금 크게 잡는다.
float Function GetArrivalDistance()
	if NearArrival == 1
		return NEAR_ARRIVAL_DISTANCE
	endif
	return 300.0
EndFunction

; ref가 커스텀 목적지용 마커(MarkerDB의 PlayerMapMarker*)인지.
bool Function IsCustomDstMarkerRef(ObjectReference ref)
	if ref == None
		return false
	endif
	if ref == MarkerDBScript.PlayerMapMarkerCommonwealth || ref == MarkerDBScript.PlayerMapMarkerFarHarbor || ref == MarkerDBScript.PlayerMapMarkerNukaWorld
		return true
	endif
	; 실내/마커 DB가 없는 월드스페이스용 마커
	return MarkerDBScript.IsLocalCustomDstMarker(ref)
EndFunction

; (x, y)가 목적지 계산에 쓴 마커 좌표(Raw) 또는 우리가 스냅해 놓은 좌표(Snap)와 같은 자리인지.
bool Function IsKnownCustomMarkerPos(float x, float y)
	if SUP_F4SE.GetDistanceBetweenPoints(x, CustomMarkerRawX, y, CustomMarkerRawY, 0, 0) <= CUSTOM_MARKER_MOVE_TOLERANCE
		return true
	endif
	return SUP_F4SE.GetDistanceBetweenPoints(x, CustomMarkerSnapX, y, CustomMarkerSnapY, 0, 0) <= CUSTOM_MARKER_MOVE_TOLERANCE
EndFunction

; 출발 직전에 호출한다. 목적지가 커스텀 마커일 때, 단축키를 누른 시점 이후로 Pip-Boy 마커가
; 바뀌었는지 확인해서 바뀌었으면 새 마커로 목적지를 다시 계산한다.
; 반환값: true = 출발해도 됨, false = 출발 취소(안내는 여기서 한다).
bool Function RevalidateCustomDestination()
	if !bCustomMarkerPosValid || CurrentCustomDstMarker == None || DstMarker.GetReference() != CurrentCustomDstMarker
		return true ; 메뉴에서 고른 목적지 등 커스텀 마커 걷기가 아니다.
	endif
	SUP_F4SE:SUPReferenceInfo pipboyMarker = SUP_F4SE.GetPlayerMapMarkerInfo()
	if !pipboyMarker || !pipboyMarker.exists
		; 우리 자신의 SetPlayerMapMarker(스냅)가 진행 중인 순간일 수 있으므로 한 번 더 확인한다.
		Utility.Wait(0.2)
		pipboyMarker = SUP_F4SE.GetPlayerMapMarkerInfo()
	endif
	if !pipboyMarker || !pipboyMarker.exists
		Debug.Trace("AutoWalk: RevalidateCustomDestination(): custom marker was removed before departure. Not starting.", 1)
		Debug.Notification("AutoWalk: Custom marker was removed. Walking cancelled.")
		return false
	endif
	if IsKnownCustomMarkerPos(pipboyMarker.X, pipboyMarker.Y)
		return true
	endif
	Debug.Trace("AutoWalk: RevalidateCustomDestination(): custom marker changed before departure: (" + CustomMarkerRawX as Int + ", " + CustomMarkerRawY as Int + ") -> (" + pipboyMarker.X as Int + ", " + pipboyMarker.Y as Int + "). Recalculating destination.", 1)
	ObjectReference newMarker = GetCustomDstMarker()
	if newMarker == None
		Debug.Trace("AutoWalk: RevalidateCustomDestination(): failed to recalculate destination. Not starting.", 1)
		Debug.Notification("AutoWalk: Custom marker changed. Press the hotkey again to start.")
		return false
	endif
	CurrentCustomDstMarker = newMarker
	dstName = "Custom Destination"
	DstMarker.ForceRefTo(newMarker)
	return true
EndFunction
  
Event Mors:AutoWalkMarkerDB.UpdateCustomDestination(AutoWalkMarkerDB akSender, Var[] _args)
	AutoWalkMarkerDB:CustomDestinationMarkerInfo markerInfo = _args[0] as AutoWalkMarkerDB:CustomDestinationMarkerInfo
	; 로컬 마커(isLocal: 실내/마커 DB가 없는 월드스페이스)는 nearestStaticMarker가 원래 없다.
	if markerInfo == None || (markerInfo.nearestStaticMarker == None && !markerInfo.isLocal)
		; 보정 도중 마커가 바뀌어 정보가 비워진 경우. None을 그대로 쓰면 목적지가 (0, 0, 0)으로 옮겨진다.
		Debug.Trace("AutoWalk: UpdateCustomDestination(" + GetState() + " State): empty marker info. Ignoring.", 1)
		return
	endif
	if markerInfo.isLocal
		Debug.trace("AutoWalk: UpdateCustomDestination("+ GetState() +" State): local (" + markerInfo.playerMarkerX as Int+ ", " + markerInfo.playerMarkerY as Int +", " + markerInfo.playerMarkerZ as Int+ ")", 1)
	else
		Debug.trace("AutoWalk: UpdateCustomDestination("+ GetState() +" State):" + "(" + markerInfo.nearestStaticMarker.x as Int+ ", " + markerInfo.nearestStaticMarker.y as Int +", " + markerInfo.playerMarkerZ as Int+ ")", 1)
	endif
	UpdateCustomDestination(markerInfo)
EndEvent
  
Function UpdateCustomDestination(AutoWalkMarkerDB:CustomDestinationMarkerInfo markerInfo)

	; 이 이벤트가 옮겨 놓을 Pip-Boy 마커 좌표(아래 분기와 같은 규칙).
	float targetX = markerInfo.playerMarkerX
	float targetY = markerInfo.playerMarkerY
	if !markerInfo.isLocal && markerInfo.nearestStaticMarkerDistance <= 3000
		if markerInfo.nearestStaticMarkerHasFix
			targetX = markerInfo.nearestStaticMarkerFixX
			targetY = markerInfo.nearestStaticMarkerFixY
		else
			targetX = markerInfo.nearestStaticMarker.x
			targetY = markerInfo.nearestStaticMarker.y
		endif
	endif
	; 보정(지면 Z 측정 등)은 수 초 걸리므로, 그 사이 유저가 마커를 다른 곳에 새로 찍었을 수 있다.
	; 현재 마커가 이 이벤트의 원래 좌표도, 스냅 목표 좌표도 아니면 이전 마커에 대한 낡은 이벤트다.
	; 그대로 처리하면 목적지와 Pip-Boy 마커가 이전 위치로 되돌아가 버리므로 무시한다.
	SUP_F4SE:SUPReferenceInfo pipboyMarker = SUP_F4SE.GetPlayerMapMarkerInfo()
	if pipboyMarker && pipboyMarker.exists
		float dRaw = SUP_F4SE.GetDistanceBetweenPoints(pipboyMarker.X, markerInfo.playerMarkerX, pipboyMarker.Y, markerInfo.playerMarkerY, 0, 0)
		float dTarget = SUP_F4SE.GetDistanceBetweenPoints(pipboyMarker.X, targetX, pipboyMarker.Y, targetY, 0, 0)
		if dRaw > CUSTOM_MARKER_MOVE_TOLERANCE && dTarget > CUSTOM_MARKER_MOVE_TOLERANCE
			Debug.Trace("AutoWalk: UpdateCustomDestination: stale event for a previous marker (" + markerInfo.playerMarkerX as Int + ", " + markerInfo.playerMarkerY as Int + "), current marker=(" + pipboyMarker.X as Int + ", " + pipboyMarker.Y as Int + "). Ignoring.", 1)
			return
		endif
	endif
	; 아래에서 SetPlayerMapMarker로 마커를 옮기기 전에 기록해 둔다(RevalidateCustomDestination이 변경으로 오인하지 않도록).
	CustomMarkerSnapX = targetX
	CustomMarkerSnapY = targetY

	if bWalking
		; 목적지가 확정됐다. 정지 판정 보류를 끝내고, 여기서부터 경로 탐색 시간을 새로 센다.
		AWR_JitterMonitor.HoldIdleCheck(0.0)
		CancelTimer(TimerCheckArrival)
		ObjectReference _dst = CurrentCustomDstMarker
		if _dst == None
			_dst = DstMarker.GetReference()
		endIf
		float dist = 9999.0
		if _dst
			dist = SUP_F4SE.GetDistanceBetweenPoints(_dst.X, PlayerRef.x, _dst.Y, PlayerRef.y, 0, 0 )
		endIf
		if dist < 5000.0
		arrivalCheckInterval = 1.0
		else
		arrivalCheckInterval = 3.0
		endif
		StartTimer(arrivalCheckInterval, TimerCheckArrival)
	endif

	if markerInfo.isLocal
		; 실내/마커 DB가 없는 월드스페이스: 스냅할 정적 마커가 없으므로 마커 좌표 그대로 간다.
		; Pip-Boy 마커는 건드리지 않는다. (X/Y가 그대로이고, 실내는 SetPlayerMapMarker에 넘길 월드스페이스가 없다.)
		dstName = "Custom Destination"
		if MarkerDBScript.IsLocalCustomDstMarker(CurrentCustomDstMarker)
			Debug.Trace("AutoWalk: UpdateCustomDestination: local destination updated to (" + markerInfo.playerMarkerX as Int+ ", " + markerInfo.playerMarkerY as Int +", " + markerInfo.playerMarkerZ as Int+ ")", 1)
			MarkerDBScript.PositionCustomDstMarker(CurrentCustomDstMarker, true, markerInfo.playerMarkerX, markerInfo.playerMarkerY, markerInfo.playerMarkerZ)
		else
			; 그 사이 목적지가 다른 종류(메뉴 목적지, 월드 맵 마커)로 바뀌었다. 그 마커를 실내 좌표로 옮기면 안 된다.
			Debug.Trace("AutoWalk: UpdateCustomDestination: local marker info but current destination is " + CurrentCustomDstMarker + ". Ignoring.", 1)
		endif
	elseif markerInfo.nearestStaticMarkerDistance <= 3000
		if !bOnlyDiscovered || markerInfo.nearestStaticMarker.IsMapMarkerVisible()
			dstName = markerInfo.nearestStaticMarkerName
		else
			dstName = "Custom Destination"
		endif

		float X
		float y
		float Z
		if markerInfo.nearestStaticMarkerHasFix
			x = markerInfo.nearestStaticMarkerFixX
			y = markerInfo.nearestStaticMarkerFixY
			z = markerInfo.nearestStaticMarkerFixZ
			Debug.Trace("AutoWalk: UpdateCustomDestination: nearestStaticMarkerHasFix=" + markerInfo.nearestStaticMarkerHasFix, 1)
		else
			x = markerInfo.nearestStaticMarker.x
			y = markerInfo.nearestStaticMarker.y
			z = markerInfo.nearestStaticMarker.z
		endif

		Debug.Trace("AutoWalk: UpdateCustomDestination: PlayerMarker updated to exact static marker \"" + markerInfo.nearestStaticMarkerName + "\"" + "(" + x as Int+ ", " + y as Int +", " + z as Int+ ")[" + markerInfo.nearestStaticMarker +"]", 1)

		CurrentCustomDstMarker.SetPosition(x, y, z)
		; 플레이어가 Diamond City 같은 별도 월드스페이스에 있어도 마커는 원래 찍힌 월드스페이스에 다시 놓아야 한다.
		WorldSpace markerWS = MarkerDBScript.GetCustomMarkerWorldSpace()
		Debug.Trace("AutoWalk: UpdateCustomDestination: Before SetPlayerMapMarker: " + markerWS + "(" + x + ", " + y +", " + z+ ")", 1)
		MarkerDBScript.SetPlayerMapMarker(markerWS, x, y, z)
		; DstMarker.ForceRefTo(CurrentCustomDstMarker)
	else
		if !bOnlyDiscovered || markerInfo.nearestStaticMarker.IsMapMarkerVisible()
			dstName = "(Near) " + markerInfo.nearestStaticMarkerName
		else
			dstName = "Custom Destination"
		endif
		Debug.Trace("AutoWalk: UpdateCustomDestination: PlayerMarker updated to \"(Near) " + markerInfo.nearestStaticMarkerName + "\"" + "(" + markerInfo.playerMarkerX as Int+ ", " + markerInfo.playerMarkerY as Int +", " + markerInfo.playerMarkerZ as Int+ ")", 1)
		CurrentCustomDstMarker.SetPosition(markerInfo.playerMarkerX, markerInfo.playerMarkerY, markerInfo.playerMarkerZ)
		; if markerInfo.playerMarkerCell == PlayerRef.GetParentCell()
		;   ; 진입방향 맞추기
		;   Debug.Trace("AutoWalk: UpdateCustomDestination: PlayerMarker angle " + "(" + CurrentCustomDstMarker.GetAngleX() as Int+ ", " + CurrentCustomDstMarker.GetAngleY() as Int +", " + CurrentCustomDstMarker.GetAngleZ() as Int+ ")", 1)
		;   Debug.Trace("AutoWalk: UpdateCustomDestination: Player angle " + "(" + PlayerRef.GetAngleX() as Int+ ", " + PlayerRef.GetAngleY() as Int +", " + PlayerRef.GetAngleZ() as Int+ ")", 1)
		;   Debug.Trace("AutoWalk: UpdateCustomDestination: MorsAW_PlayerMarker Parent Cell" + "[" + CurrentCustomDstMarker.GetParentCell() + "]", 1)
		;   ; 동일 셀만 되는 것인지?
		;   CurrentCustomDstMarker.TranslateTo(CurrentCustomDstMarker.GetPositionX(), CurrentCustomDstMarker.GetPositionY(), CurrentCustomDstMarker.GetPositionZ(), PlayerRef.GetAngleX(), PlayerRef.GetAngleY(), PlayerRef.GetAngleZ(), 40)
		;   Debug.Trace("AutoWalk: UpdateCustomDestination: PlayerMarker angle " + "(" + CurrentCustomDstMarker.GetAngleX() as Int+ ", " + CurrentCustomDstMarker.GetAngleY() as Int +", " + CurrentCustomDstMarker.GetAngleZ() as Int+ ")", 1)
		; endif

		MarkerDBScript.SetPlayerMapMarker(MarkerDBScript.GetCustomMarkerWorldSpace(), markerInfo.playerMarkerX,  markerInfo.playerMarkerY, markerInfo.playerMarkerZ)
		; DstMarker.ForceRefTo(CurrentCustomDstMarker)
	endif

	if GetState() == "walking"
	Debug.Notification("Walking to " + dstName)
	endif
	;GoToState("RESTARTING")
EndFunction

