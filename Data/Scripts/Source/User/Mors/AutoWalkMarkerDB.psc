ScriptName Mors:AutoWalkMarkerDB Extends Quest

; ==========================
; === STRUCT DEFINITIONS ===
; ==========================

Struct Grid
  float worldXStart
  float worldXEnd
  float worldYStart
  float worldYEnd
  float cellWidth
  float cellHeight
  float worldWidth
  float worldHeight
  int numCols
  int numRows
EndStruct

Struct GridCell
  float x1
  float x2
  float y1
  float y2
  FormList markers
EndStruct

Struct CustomDestinationMarkerInfo
  float playerMarkerX
  float playerMarkerY
  float playerMarkerZ
  ObjectReference nearestStaticMarker
  float nearestStaticMarkerDistance
  string nearestStaticMarkerName
  bool playerMarkerZProbed
  bool nearestStaticMarkerHasFix
  float nearestStaticMarkerFixX
  float nearestStaticMarkerFixY
  float nearestStaticMarkerFixZ
  ; 마커 DB가 없는 공간(실내, Diamond City 같은 작은 월드스페이스)에 찍힌 마커인지.
  ; true면 nearestStaticMarker 없이 마커 좌표 그대로가 목적지다. (세이브 호환을 위해 맨 뒤에 추가)
  bool isLocal
  ; 로컬 마커 정보가 만들어진 공간. 실내면 localCell, 실외(DiamondCity 등)면 localWorldSpace만 채운다.
  ; 좌표는 그 공간 안에서만 의미가 있으므로 플레이어가 그 공간을 벗어나면 이 정보는 쓰지 않는다.
  Cell localCell
  WorldSpace localWorldSpace
EndStruct

; ============================
; === PROPERTY DEFINITIONS ===
; ============================

Grid Property GridCommonwealth Auto Const
Grid Property GridFarHarbor Auto Const
Grid Property GridNukaWorld Auto Const
; Property: GridCellsCommonwealth, GridCellsFarHarbor, GridCellsNukaWorld
; Type: GridCell[]
; Description: Each grid cell contains a list of map markers. Indexed by their position in the world.
GridCell[] Property GridCellsCommonwealth Auto Const
GridCell[] Property GridCellsFarHarbor Auto Const
GridCell[] Property GridCellsNukaWorld Auto Const

Actor Property PlayerRef Auto Const Mandatory
FormList Property Blacklist Auto Const
FormList Property DebugList Auto Const
; Property: UserMarkerListCommonwealth, UsedUserMarkerListCommonwealth, UserMarkerListFarHarbor, UsedUserMarkerListFarHarbor, UserMarkerListNukaWorld, UsedUserMarkerListNukaWorld
; Type: FormList
; Description: Holds lists of user map markers for different worldspaces.
;           The lists can be used to store user-defined map markers that can be dynamically added or removed.
;           Used lists are for markers that are currently in use by user placing them on the map.
FormList Property UserMarkerListCommonwealth Auto Const
FormList Property UsedUserMarkerListCommonwealth Auto Const
FormList Property UserMarkerListFarHarbor Auto Const
FormList Property UsedUserMarkerListFarHarbor Auto Const
FormList Property UserMarkerListNukaWorld Auto Const
FormList Property UsedUserMarkerListNukaWorld Auto Const
; Property: ExtraMarkerListCommonwealth
; Type: FormList
; Description: Holds a list of extra marker references.
;              This list can be used to hold additional map markers which can move around the world. not like other static/fixed markers.
;              Grid search mechanism will not be used for this list.
FormList Property ExtraMarkerListCommonwealth Auto Const
FormList Property ExtraMarkerListFarHarbor Auto Const
FormList Property ExtraMarkerListNukaWorld Auto Const

Location Property CommonwealthLocation Auto Const
Location Property FarHarborLocation Auto Const
Location Property NukaWorldLocation Auto Const

WorldSpace Property WorldSpaceCommonwealth Auto Const
WorldSpace Property WorldSpaceDiamondCity Auto Const
WorldSpace Property WorldSpaceGoodNeighbor Auto Const
WorldSpace Property WorldSpaceSanctuaryHills Auto Const
WorldSpace Property WorldSpaceFarHarbor Auto Const
WorldSpace Property WorldSpaceNukaWorld Auto Const

Form Property GroundProbeForm Auto Const

ObjectReference Property PlayerMapMarkerCommonwealth Auto Const
ObjectReference Property PlayerMapMarkerFarHarbor Auto Const
ObjectReference Property PlayerMapMarkerNukaWorld Auto Const
; 실내/마커 DB가 없는 월드스페이스용 목적지 마커(선택). ESP에서 채우지 않으면 런타임에 하나 만들어 쓴다.
; 위 세 마커와 달리 MoveTo로 플레이어가 있는 공간으로 옮겨 다닌다.
ObjectReference Property PlayerMapMarkerLocal Auto Const
Message Property MessageRebuildDB Auto

; Hidden properties for saving user map marker names. Each property corresponds to MCM's UI element tyed as "textinput".
; User can see their placed markers in the MCM and edit their names.
; MCM "Show/Hide User Marker" 스위치가 표시하는 값. 실제 상태는 gDisplayUserMarkers이고 이 프로퍼티는 그 사본이다.
; (예전에는 스위치에 값 저장 위치가 없어 MCM을 열 때마다 OFF로 표시됐다.)
; 이름을 바꾸면 MCM config.json의 바인딩이 끊어진다.
bool Property bDisplayUserMarkers = false Auto Hidden
String Property markerSlot0 Auto Hidden
String Property markerSlot1 Auto Hidden
String Property markerSlot2 Auto Hidden
String Property markerSlot3 Auto Hidden
String Property markerSlot4 Auto Hidden
String Property markerSlot5 Auto Hidden
String Property markerSlot6 Auto Hidden
String Property markerSlot7 Auto Hidden
String Property markerSlot8 Auto Hidden
String Property markerSlot9 Auto Hidden
String Property markerSlot10 Auto Hidden
String Property markerSlot11 Auto Hidden
String Property markerSlot12 Auto Hidden
String Property markerSlot13 Auto Hidden
String Property markerSlot14 Auto Hidden
String Property markerSlot15 Auto Hidden
String Property markerSlot16 Auto Hidden
String Property markerSlot17 Auto Hidden
String Property markerSlot18 Auto Hidden
String Property markerSlot19 Auto Hidden
String Property markerSlot20 Auto Hidden
String Property markerSlot21 Auto Hidden
String Property markerSlot22 Auto Hidden
String Property markerSlot23 Auto Hidden
String Property markerSlot24 Auto Hidden
String Property markerSlot25 Auto Hidden
String Property markerSlot26 Auto Hidden
String Property markerSlot27 Auto Hidden
String Property markerSlot28 Auto Hidden
String Property markerSlot29 Auto Hidden

CustomEvent UpdateCustomDestination



; =======================
; === STATE VARIABLES ===
; =======================
int Function AWR_DB_STATE_NOT_READY()
    Return 0 
EndFunction
int Function AWR_DB_STATE_BUILDING()
    Return 1
EndFunction
int Function AWR_DB_STATE_READY()
    Return 2
EndFunction

int databaseState = 0

ObjectReference[] allStaticRefs
int staticRefsIndex = 0
int totalStaticObjects = 0
int foundMapMarkerObjects = 0
float buildProgress = 0.0
float lastNotificationTime = 0.0
bool isCalibrating = false
; 보정(CalibrateCustomDestinationMarker)이 진행 중일 때 마커가 바뀐 채로 새 요청이 들어왔음을 표시한다.
; 진행 중인 보정이 끝나면 새 마커 기준으로 한 번 더 보정한다.
bool bCalibrationRerunRequested = false
; DB를 다시 지은 직후에는 스캔이 사용하지 않는 사용자 마커까지 그리드에 넣었을 수 있으므로,
; 다음 RefreshUserMapMarkerUsedList에서 미사용 마커도 그리드에서 확인/제거한다(평소에는 생략).
bool bUserMarkerDeepRefreshPending = false
bool isFilterMapMarkersScheduled = false
bool isCompleteBuildingScheduled = false

WorldSpace lastPlayerWorldSpace = None
; PlayerMapMarkerLocal이 비어 있을 때 런타임에 만든 목적지 마커 (GetLocalCustomDstMarker)
ObjectReference localDstMarkerRef = None
; 로컬 목적지 마커를 마지막으로 놓은 자리와 공간("핀").
; 로컬 마커는 플레이어가 그 공간 안에 있을 때만 옮겨 놓을 수 있다(플레이어가 앵커). 그래서 Diamond City 안에 마커를
; 찍고 밖으로 나오면 "Unsupported worldspace"로 출발하지 못했다(2026-12-13). 마커를 찍는 순간에는 플레이어가 그 공간에
; 있으므로, 그때 목적지 마커를 미리 옮겨 놓고 자리를 기억해 두면 나중에 다른 공간에서도 그대로 목적지로 쓸 수 있다.
bool localPinValid = false
float localPinX = 0.0
float localPinY = 0.0
float localPinZ = 0.0
Cell localPinCell = None           ; 실내에 놓았으면 그 셀
WorldSpace localPinWorldSpace = None ; 실외에 놓았으면 그 월드스페이스
float LOCAL_PIN_TOLERANCE = 50.0 const
CustomDestinationMarkerInfo currentDestinationMarkerInfo = None

; ----- 지면 Z 측정 실패 표시값 -----
; FO4 월드의 지면 Z는 음수일 수 있다(해안선, Far Harbor, 지하 지형 등). 따라서 -1.0 같은 값을
; "측정 실패"로 쓰면 실제 지면 Z가 -1.0 이하인 곳에서 정상 결과가 실패로 오인된다.
; 엔진 월드 좌표 범위(수만 유닛)를 한참 벗어나는 값을 실패 표시로 쓰고, 판정은 IsValidZ()로만 한다.
float INVALID_Z = -1000000.0 const

; ----- 목적지 지면 Z 재측정 상태 -----
; 지면 측정(GetGroundZ)이 진행 중인지. 프로브 중복 생성/RayCast 중복 호출을 막는다.
bool bGroundProbeInProgress = false
; 마지막 GetGroundZ가 어떤 방법으로 결과를 냈는지 (GROUND_PROBE_*)
int lastGroundProbeMode = 0
; 마지막 GetGroundZ에서 목적지 셀이 attached였는지(= 중력 낙하/RayCast를 실제로 시도했는지).
; false면 로딩 딜레이 등으로 "아직 측정 불가" 상태였던 것이므로 재측정 횟수를 소모하지 않는다.
bool lastGroundProbeAttached = false
; 마지막 GetGroundZ의 navmesh 스냅이 수평으로 얼마나 벗어났는지. 크면 엉뚱한 곳(다른 층/다른 방)의 navmesh다.
float lastGroundProbeNavmeshDriftXY = 0.0
; 로컬 마커에서 navmesh 스냅 결과를 믿을 수 있는 수평 거리 한계.
; (2026-12-13 로그: 정상 0~27, 비정상 841~3430. Institute에서 3430 벗어난 곳의 Z=253을 받았는데 실제 바닥은 0이었다.)
float LOCAL_NAVMESH_MAX_DRIFT = 512.0 const
int GROUND_PROBE_NONE = 0 const
int GROUND_PROBE_NAVMESH = 1 const
int GROUND_PROBE_GRAVITY = 2 const
int GROUND_PROBE_RAYCAST = 3 const
; 목적지 셀이 로드 그리드에 들어온 뒤의 재측정 시도 횟수(목적지별). 무한 재측정 방지.
CustomDestinationMarkerInfo groundReprobeInfo = None
int groundReprobeCount = 0
int GROUND_REPROBE_MAX = 3 const

; ====================
; === QUEST EVENTS ===
; ====================

Event OnQuestInit()
  Debug.Trace("AutoWalk: OnQuestInit", 1)
  Debug.Notification("AutoWalk: Installed.")
  RegisterForRemoteEvent(PlayerRef, "OnPlayerLoadGame")
  RegisterForExternalEvent("OnMCMOpen", "OnMCMOpen")
  RegisterForExternalEvent("OnMCMClose", "OnMCMClose")
EndEvent

Event Actor.OnPlayerLoadGame(Actor sender)
  Debug.Trace("AutoWalk: OnPlayerLoadGame.", 1)
  SUP_F4SE.RegisterForSUPEvent("OnPlayerMapMarkerStateChange", self as Form, "Mors:AutoWalkMarkerDB", "OnPlayerMapMarkerStateChange", true, false)
  SUP_F4SE.RegisterForSUPEvent("OnCellChange", self as Form, "Mors:AutoWalkMarkerDB", "OnCellChange", true, false)
  isCalibrating = false
  bCalibrationRerunRequested = false
  bDisplayUserMarkers = gDisplayUserMarkers ; MCM 스위치 표시를 실제 상태에 맞춘다(이 프로퍼티가 없던 세이브 포함)

  ; 사용자 마커 JSON은 월드스페이스당 한 번만 읽어서 이름 적용과 리스트 복원에 함께 쓴다.
  UserMarkerJsonEntry[] entriesCommonwealth = LoadUserMapMarkerEntries(WorldSpaceCommonwealth)
  UserMarkerJsonEntry[] entriesFarHarbor = LoadUserMapMarkerEntries(WorldSpaceFarHarbor)
  UserMarkerJsonEntry[] entriesNukaWorld = LoadUserMapMarkerEntries(WorldSpaceNukaWorld)

  ;  (Pip-Boy 지도 라벨 문제 해결 시도의 일환으로) 이름만 먼저 빠르게 다시 적용한다.
  ; (아래 databaseState가 BUILDING이면 RefreshUserMapMarkerUsedList를 건너뛰므로,
  ;  이름 적용은 이 빠른 경로에서 항상 수행한다.)
  ApplyUserMapMarkerNamesWithEntries(WorldSpaceCommonwealth, entriesCommonwealth)
  ApplyUserMapMarkerNamesWithEntries(WorldSpaceFarHarbor, entriesFarHarbor)
  ApplyUserMapMarkerNamesWithEntries(WorldSpaceNukaWorld, entriesNukaWorld)

  if databaseState == AWR_DB_STATE_BUILDING()
    lastNotificationTime = 0.0
    if totalStaticObjects == 0
      Debug.Trace("AutoWalk: OnPlayerLoadGame: Database building started but no static objects to process. Completing...", 1)
      if !isCompleteBuildingScheduled
        isCompleteBuildingScheduled = true
        CallFunctionNoWait("CompleteBuilding", None)
      endif
      return
    endif

    if staticRefsIndex < totalStaticObjects
      Debug.Trace("AutoWalk: OnPlayerLoadGame: Still building database, resuming...", 1)
      if !isFilterMapMarkersScheduled
        isFilterMapMarkersScheduled = true
        CallFunctionNoWait("FilterMapMarkers", None)
      endif
      return
    endif
  endif
  ; update user map marker usedList and spareList from json files.
  ; this is needed because FormList does not persist its contents across save/load.
  ; 모든 지원 월드스페이스를 복원한다(현재 월드스페이스가 Diamond City/실내여도 마커 이름이 유지되도록).
  ; MCM 슬롯(markerSlot*)은 프로퍼티라 세이브에 저장되고 OnMCMOpen에서 갱신되므로 여기서는 호출하지 않는다(JSON I/O 절감).
  bool deep = bUserMarkerDeepRefreshPending
  RefreshUserMapMarkerUsedListWithEntries(WorldSpaceCommonwealth, entriesCommonwealth, deep)
  RefreshUserMapMarkerUsedListWithEntries(WorldSpaceFarHarbor, entriesFarHarbor, deep)
  RefreshUserMapMarkerUsedListWithEntries(WorldSpaceNukaWorld, entriesNukaWorld, deep)
  if deep
    bUserMarkerDeepRefreshPending = false
  endif
EndEvent

Event OnInit()
  Debug.Trace("AutoWalk: OnInit.", 1)
  SUP_F4SE.RegisterForSUPEvent("OnPlayerMapMarkerStateChange", self as Form, "Mors:AutoWalkMarkerDB", "OnPlayerMapMarkerStateChange", true, false)
EndEvent

Function OnPlayerMapMarkerStateChange(bool wasAdded, WorldSpace currentWorldSpace, float posX, float posY, float posZ)
  Debug.Trace("AutoWalk: OnPlayerMapMarkerStateChange: added=" + wasAdded + ", (" + posX + ", " + posY + "," + posZ + "), markerWS=" + WorldSpaceToString(currentWorldSpace) + ", playerWS=" + WorldSpaceToString(Game.GetPlayer().GetWorldSpace()), 1)
  Debug.Trace("AutoWalk: OnPlayerMapMarkerStateChange: Clearing currentDestinationMarkerInfo...", 1)
  currentDestinationMarkerInfo = None
  ; 로컬 마커(실내 / 마커 DB가 없는 월드스페이스)를 찍었으면, 플레이어가 그 공간에 있는 지금 목적지 마커를 옮겨 놓는다.
  ; (마커가 지워지거나 다른 종류로 바뀐 경우는 따로 지우지 않는다. 핀은 쓸 때 현재 마커 좌표와 대조한다.)
  if wasAdded
    SUP_F4SE:SUPReferenceInfo mi = SUP_F4SE.GetPlayerMapMarkerInfo()
    if IsLocalCustomMarker(mi)
      ObjectReference m = GetLocalCustomDstMarker(true)
      if m
        PositionCustomDstMarker(m, true, mi.X, mi.Y, PlayerRef.Z)
        Debug.Trace("AutoWalk: OnPlayerMapMarkerStateChange: local marker pinned at (" + localPinX as Int + ", " + localPinY as Int + "), cell=" + localPinCell + ", ws=" + WorldSpaceToString(localPinWorldSpace), 1)
      endif
    endif
  endif
EndFunction

Function OnCellChange(Cell newCell)
  Debug.Trace("AutoWalk: OnCellChange: Cell=" + newCell, 1)
  ; only if we have a pending custom destination marker to update
  if currentDestinationMarkerInfo != None
    ; 셀이 바뀌어 목적지 셀이 로드 그리드에 들어왔을 수 있으므로 재측정을 요청한다.
    ; (이미 확정됐거나 / 목적지가 아직 로드 그리드 밖이거나 / 측정 중이면 ReRequestGroundZ가
    ;  즉시 리턴하므로 프로브 생성·RayCast·이벤트 전송이 일어나지 않는다.)
    ReRequestGroundZ()
  Else
    Debug.Trace("AutoWalk: OnCellChange: No pending custom destination marker to update.", 1)
  endif
EndFunction

; ======================
; === GRID FUNCTIONS ===
; ======================

Int Function GetContainingCellIndex(Grid grid, float x, float y)
  int xIdx = Math.Floor((x - grid.worldXStart) / grid.cellWidth)
  int yIdx = Math.Floor((y - grid.worldYStart) / grid.cellHeight)
  if xIdx < 0 || yIdx < 0 || xIdx > grid.numCols - 1 || yIdx > grid.numRows - 1
    Debug.Trace("AutoWalk: GetContainingCellIndex(): grid=" + grid + " xIdx=" + xIdx + ", yIdx=" + yIdx + ", x=" + x + ", y=" + y)
    return -1
  endif
  return xIdx + yIdx * grid.numCols
EndFunction

Int[] Function GetSearchCellIndexes(Grid grid, float x, float y)
  Int[] cells = new Int[9]
  cells[0] = GetContainingCellIndex(grid, x, y)
  cells[1] = GetContainingCellIndex(grid, x, y + grid.cellHeight)
  cells[2] = GetContainingCellIndex(grid, x + grid.cellWidth, y + grid.cellHeight)
  cells[3] = GetContainingCellIndex(grid, x + grid.cellWidth, y)
  cells[4] = GetContainingCellIndex(grid, x + grid.cellWidth, y - grid.cellHeight)
  cells[5] = GetContainingCellIndex(grid, x, y - grid.cellHeight)
  cells[6] = GetContainingCellIndex(grid, x - grid.cellWidth, y - grid.cellHeight)
  cells[7] = GetContainingCellIndex(grid, x - grid.cellWidth, y)
  cells[8] = GetContainingCellIndex(grid, x - grid.cellWidth, y + grid.cellHeight)
  return cells
EndFunction

; =========================
; === DATABASE BUILDING ===
; =========================

; Starts the process of building the map marker database.
Function BuildMapMarkerDatabase()

  Debug.MessageBox("Please exit MCM to begin building the map marker database.")
	Utility.Wait(0.5)

  if databaseState == AWR_DB_STATE_BUILDING()
    Debug.Trace("AutoWalk: BuildMapMarkerDatabase() called while already building. Aborting.", 1)
    return
  endif

  int response = MessageRebuildDB.Show()
  if response != 0
    return
  endif

  databaseState = AWR_DB_STATE_BUILDING()
  currentDestinationMarkerInfo = None

  UsedUserMarkerListCommonwealth.Revert()
  UsedUserMarkerListFarHarbor.Revert()
  UsedUserMarkerListNukaWorld.Revert()
  ExtraMarkerListCommonwealth.Revert()
  ExtraMarkerListFarHarbor.Revert()
  ExtraMarkerListNukaWorld.Revert()

  int i = 0
  while i < GridCellsCommonwealth.Length
    GridCellsCommonwealth[i].markers.Revert()
    i += 1
  endwhile
  i = 0
  while i < GridCellsFarHarbor.Length
    GridCellsFarHarbor[i].markers.Revert()
    i += 1
  endwhile
  i = 0
  while i < GridCellsNukaWorld.Length
    GridCellsNukaWorld[i].markers.Revert()
    i += 1
  endwhile

  CallFunctionNoWait("ScanAllStaticMarkers", None)
EndFunction

; Scans all static references to find map markers and starts filtering.
Function ScanAllStaticMarkers()
  isFilterMapMarkersScheduled = false
  isCompleteBuildingScheduled = false
  lastNotificationTime = 0.0

  Debug.Trace("AutoWalk: ScanAllStaticMarkers() called...", 1)
  Debug.Notification("AutoWalk: Starting scan of all map markers...")

  BuildBlacklist()

  string[] types = new string[1]
  types[0] = "STAT"
  allStaticRefs = GardenOfEden2.FindAllReferencesWithFormType(types, PlayerRef, -1)
  if allStaticRefs == None || allStaticRefs.Length < 1
    Debug.Trace("AutoWalk: ERROR: GardenOfEden2.FindAllReferencesWithFormType() returned zero references.", 1)
    return
  endif
  buildProgress = 0.0
  foundMapMarkerObjects = 0
  totalStaticObjects = allStaticRefs.Length

  isFilterMapMarkersScheduled = true
  CallFunctionNoWait("FilterMapMarkers", None)
EndFunction

; Builds the blacklist of map markers to ignore.
Function BuildBlacklist()
  Blacklist.Revert()
  if Game.IsPluginInstalled("CartographersMapMarkers Commonwealth.esp")
    int formid = 0x28008FBF
    int index = 0
    while index < 50
      Form f = Game.GetFormFromFile(formid + index, "CartographersMapMarkers Commonwealth.esp") as Form
      if f
        Debug.Trace("AutoWalk: Adding formid [" + GardenOfEden.IntToHex(f.GetFormId(), true) + "] to blacklist...", 1)
        Blacklist.AddForm(f)
      endif
      index += 1
    endwhile
  endif

  if Game.IsPluginInstalled("CartographersMapMarkers FarHarbor.esp")
    int formid = 0x52019DB1
    int index = 0
    while index < 20
      Form f = Game.GetFormFromFile(formid + index, "CartographersMapMarkers FarHarbor.esp") as Form
      if f
        Debug.Trace("AutoWalk: Adding formid [" + GardenOfEden.IntToHex(f.GetFormId(), true) + "] to blacklist...", 1)
        Blacklist.AddForm(f)
      endif
      index += 1
    endwhile
  endif

  if Game.IsPluginInstalled("CartographersMapMarkers NukaWorld.esp")
    int formid = 0x5300218D
    int index = 0
    while index < 20
      Form f = Game.GetFormFromFile(formid + index, "CartographersMapMarkers NukaWorld.esp") as Form
      if f
        Debug.Trace("AutoWalk: Adding formid [" + GardenOfEden.IntToHex(f.GetFormId(), true) + "] to blacklist...", 1)
        Blacklist.AddForm(f)
      endif
      index += 1
    endwhile
  endif

  if Game.IsPluginInstalled("BusMod.esl")
    int busCommonwealth = 0x164 ; .esl formid limit is 0xfff
    int busFarHarbor = 0x16C
    int busNukaWorld = 0x167
    int[] formids = new int[3]
    formids[0] = busCommonwealth
    formids[1] = busFarHarbor
    formids[2] = busNukaWorld
    int idx = 0
    while idx < formids.Length
      Form f = Game.GetFormFromFile(formids[idx], "BusMod.esl") as Form
      if f
        Debug.Trace("AutoWalk: Adding formid [" + GardenOfEden.IntToHex(f.GetFormId(), true) + "] to blacklist...", 1)
        Blacklist.AddForm(f)
      endif
      idx += 1
    endwhile
    ExtraMarkerListCommonwealth.AddForm(Game.GetFormFromFile(busCommonwealth, "BusMod.esl") as Form)
    ExtraMarkerListFarHarbor.AddForm(Game.GetFormFromFile(busFarHarbor, "BusMod.esl") as Form)
    ExtraMarkerListNukaWorld.AddForm(Game.GetFormFromFile(busNukaWorld, "BusMod.esl") as Form)
  endif
EndFunction

; Filters static references to find map markers and adds them to the appropriate grid cell or debug list.
Function FilterMapMarkers()
  isFilterMapMarkersScheduled = false
  int limit = 200 ; Limit to prevent long processing time
  while staticRefsIndex < totalStaticObjects && limit > 0
    ObjectReference ref = allStaticRefs[staticRefsIndex]
    if SUP_F4SE.IsMapMarker(ref)
      WorldSpace ws = ref.GetWorldSpace()
      string name = SUP_F4SE.MapMarkerGetName(ref)
      Debug.Trace("AutoWalk: Marker[" + GardenOfEden.IntToHex(ref.GetFormId(), true) + "](" + name + ", " + WorldSpaceToString(ws) + ", (" + ref.x + ", " + ref.y + ", " + ref.z + "))", 1)
      if Blacklist.Find(ref) < 0
        int cellIndex = -1
        GridCell[] cells = None
        if ws == WorldSpaceCommonwealth
          cellIndex = GetContainingCellIndex(GridCommonwealth, ref.x, ref.y)
          cells = GridCellsCommonwealth
        elseif ws == WorldSpaceFarHarbor
          cellIndex = GetContainingCellIndex(GridFarHarbor, ref.x, ref.y)
          cells = GridCellsFarHarbor
        elseif ws == WorldSpaceNukaWorld
          cellIndex = GetContainingCellIndex(GridNukaWorld, ref.x, ref.y)
          cells = GridCellsNukaWorld
        endif
        if cellIndex > -1
          cells[cellIndex].markers.AddForm(ref)
          Debug.Trace("AutoWalk: Added to cell [" + cellIndex + "] [" + WorldSpaceToString(ws) + "]", 1)
        else
          Debug.Trace("AutoWalk: ERROR: No cell found for [" + GardenOfEden.IntToHex(ref.GetFormId(), true) + "]", 1)
          if ws == WorldSpaceCommonwealth || ws == WorldSpaceFarHarbor
            DebugList.AddForm(ref)
          endif
        endif
        foundMapMarkerObjects += 1
      else
        Debug.Trace("AutoWalk: Not adding blacklisted formid [" + GardenOfEden.IntToHex(ref.GetFormId(), true) + "]", 1)
      endif
    endif
    buildProgress = (staticRefsIndex / totalStaticObjects as float) * 100
    staticRefsIndex += 1
    limit -= 1
  endwhile

  if (Utility.GetCurrentRealTime() - lastNotificationTime > 10.0)
    lastNotificationTime = Utility.GetCurrentRealTime()
    ShowDBBuildingProgress()
  endif

  if staticRefsIndex < totalStaticObjects
    if !isFilterMapMarkersScheduled
      isFilterMapMarkersScheduled = true
      Utility.Wait(0.1)
      CallFunctionNoWait("FilterMapMarkers", None)
    endif
  else
    if !isCompleteBuildingScheduled
      isCompleteBuildingScheduled = true
      CallFunctionNoWait("CompleteBuilding", None)
    endif
  endif
EndFunction

; Finalizes the database build process and reports results.
Function CompleteBuilding()
  isCompleteBuildingScheduled = false
  Debug.Trace("AutoWalk: CompleteBuilding() called...", 1)
  allStaticRefs = None
  staticRefsIndex = 0
  foundMapMarkerObjects = 0
  totalStaticObjects = 0
  lastNotificationTime = 0.0

  int i = 0
  int countCW = 0
  while i < GridCellsCommonwealth.Length
    countCW += GridCellsCommonwealth[i].markers.GetSize()
    i += 1
  endwhile
  Debug.Trace("AutoWalk: Commonwealth: " + countCW + " markers scanned.", 1)
  i = 0
  int countFH = 0
  while i < GridCellsFarHarbor.Length
    countFH += GridCellsFarHarbor[i].markers.GetSize()
    i += 1
  endwhile
  Debug.Trace("AutoWalk: FarHarbor: " + countFH + " markers scanned.", 1)
  i = 0
  int countNW = 0
  while i < GridCellsNukaWorld.Length
    countNW += GridCellsNukaWorld[i].markers.GetSize()
    i += 1
  endwhile
  Debug.Trace("AutoWalk: NukaWorld: " + countNW + " markers scanned.", 1)
  Debug.Trace("AutoWalk: Total: " + (countCW + countFH + countNW) + " markers scanned.", 1)
  Debug.MessageBox("AutoWalk: Building Marker DB complete.")
  Debug.Trace("AutoWalk: Building Marker DB complete.", 1)

  i = 0
  if DebugList.GetSize() > 0
    Debug.Trace("AutoWalk: Total " + DebugList.GetSize() + " missed markers: ")
  endif
  while i < DebugList.GetSize()
    ObjectReference ref = DebugList.GetAt(i) as ObjectReference
    WorldSpace ws = ref.GetWorldSpace()
    string name = SUP_F4SE.MapMarkerGetName(ref)
    Debug.Trace("AutoWalk: Missed Marker[" + GardenOfEden.IntToHex(ref.GetFormId(), true) + "](" + name + ", " + WorldSpaceToString(ws) + ", (" + ref.x + ", " + ref.y + ", " + ref.z + "))", 1)
    i += 1
  endwhile
  DebugList.Revert()

  bUserMarkerDeepRefreshPending = true
  databaseState = AWR_DB_STATE_READY()
EndFunction

; Shows progress notifications during database building.
Function ShowDBBuildingProgress()
  if databaseState != AWR_DB_STATE_READY()
    if staticRefsIndex < totalStaticObjects
      Debug.Trace("AutoWalk: Progress=(" + foundMapMarkerObjects + "/" + staticRefsIndex + "/" + totalStaticObjects + ")", 1)
      Debug.Notification("AutoWalk: Building Marker DB " + buildProgress as Int + "%...")
    else
      Debug.Trace("AutoWalk: Progress=(" + foundMapMarkerObjects + "/" + staticRefsIndex + "/" + totalStaticObjects + ") - done", 1)
      Debug.Notification("AutoWalk: Map Marker Database built successfully.")
    endif
  endif
EndFunction

; =====================================
; === CUSTOM DESTINATION MANAGEMENT ===
; =====================================
; Returns the custom destination marker ObjectReference, calibrating if needed.
ObjectReference Function GetCustomDestinationMarkerAsync()
  ObjectReference staticMarker = None
  if databaseState != AWR_DB_STATE_READY()
    Debug.Trace("AutoWalk: ERROR: Cannot start calibration; database is not ready.", 1)
    return None
  endif

  SUP_F4SE:SUPReferenceInfo markerInfo = SUP_F4SE.GetPlayerMapMarkerInfo()
  if !markerInfo || !markerInfo.exists
    Debug.Notification("AutoWalk: Please set a Custom Destination Marker in the Pip-Boy and try again.")
    Debug.Trace("AutoWalk: Please set a Custom Destination Marker in the Pip-Boy and try again.", 1)
    return None
  endif

  ; 지원 여부는 플레이어가 서 있는 월드스페이스가 아니라 마커가 찍힌 월드스페이스로 따진다.
  ; Diamond City/Goodneighbor 안에서도 Pip-Boy 지도는 Commonwealth 지도라 마커는 Commonwealth에 찍힌다.
  ; (로그 확인: Diamond City 안에서 markerWS=Commonwealth, playerWS=DiamondCity)
  ; 예전에는 플레이어 기준이라 그런 곳에서는 커스텀 마커로 출발할 수 없었다. 메뉴 목적지는 원래 출발이 됐다.
  WorldSpace ws = GetCustomMarkerWorldSpace()
  Debug.Trace("AutoWalk: GetCustomDestinationMarkerAsync: markerWS=" + WorldSpaceToString(markerInfo.MarkerWorldSpace) + ", playerWS=" + WorldSpaceToString(Game.GetPlayer().GetWorldSpace()) + ", using=" + WorldSpaceToString(ws), 1)

  ; 마커 DB가 없는 공간(실내, DiamondCity/GoodNeighbor/SanctuaryHillsWorld, 모드 월드스페이스 등)이라도
  ; 플레이어가 그 공간 안에 있으면 플레이어를 앵커로 삼아 목적지 마커를 옮겨 놓을 수 있다.
  bool isLocal = IsLocalCustomMarker(markerInfo)
  ; 다른 공간에 미리 놓아 둔 로컬 마커인지. (실내 마커는 MarkerWorldSpace가 None이라 다른 실내에 있어도
  ; isLocal로 판정되므로, 핀이 맞으면 핀의 공간을 우선한다.)
  bool isRemoteLocal = IsPinnedLocalMarker(markerInfo) && !IsPlayerInPinnedSpace()
  if isRemoteLocal
    isLocal = false
    staticMarker = GetLocalCustomDstMarker()
    Debug.Trace("AutoWalk: GetCustomDestinationMarkerAsync: local custom marker pinned in another space (cell=" + localPinCell + ", ws=" + WorldSpaceToString(localPinWorldSpace) + "), dstMarker=" + staticMarker, 1)
  elseif isLocal
    staticMarker = GetLocalCustomDstMarker(true)
    Debug.Trace("AutoWalk: GetCustomDestinationMarkerAsync: local custom marker (interior=" + PlayerRef.IsInInterior() + ", cell=" + PlayerRef.GetParentCell() + "), dstMarker=" + staticMarker, 1)
  elseif ws == WorldSpaceCommonwealth
    staticMarker = PlayerMapMarkerCommonwealth
  elseif ws == WorldSpaceFarHarbor
    staticMarker = PlayerMapMarkerFarHarbor
  elseif ws == WorldSpaceNukaWorld
    staticMarker = PlayerMapMarkerNukaWorld
  endif

  if staticMarker == None
    Debug.Trace("AutoWalk: Unsupported worldspace: " + WorldSpaceToString(ws), 1)
    Debug.Notification("AutoWalk: Unable to start walking to custom marker from here. You can use Destination Menu instead.")
    return None
  endif

  if isRemoteLocal
    ; 목적지 마커는 이미 그 공간에 놓여 있다. 여기서는 옮길 수도 높이를 잴 수도 없으므로 그대로 쓴다.
    ; 플레이어가 그 공간에 들어가면 OnCellChange -> ReRequestGroundZ가 높이를 다시 잰다.
    CustomDestinationMarkerInfo remoteInfo = new CustomDestinationMarkerInfo
    remoteInfo.playerMarkerX = localPinX
    remoteInfo.playerMarkerY = localPinY
    remoteInfo.playerMarkerZ = localPinZ
    remoteInfo.playerMarkerZProbed = false
    remoteInfo.nearestStaticMarkerName = ""
    remoteInfo.nearestStaticMarker = None
    remoteInfo.nearestStaticMarkerDistance = 0.0
    remoteInfo.isLocal = true
    remoteInfo.localCell = localPinCell
    remoteInfo.localWorldSpace = localPinWorldSpace
    currentDestinationMarkerInfo = remoteInfo
    return staticMarker
  endif

  if isCalibrating
    Debug.Trace("AutoWalk: WARNING: Calibration already in progress.", 1)
    if currentDestinationMarkerInfo
      PositionCustomDstMarker(staticMarker, isLocal, currentDestinationMarkerInfo.playerMarkerX, currentDestinationMarkerInfo.playerMarkerY, currentDestinationMarkerInfo.playerMarkerZ)
      return staticMarker
    else
      ; 진행 중인 보정은 이전 마커에 대한 것이거나(도중에 마커가 바뀜) 아직 결과를 내지 못했다.
      ; 예전에는 여기서 None을 돌려줘서 AutoWalk가 이전 목적지로 출발했다.
      ; 현재 마커 좌표로 목적지를 잡아 두고, 진행 중인 보정이 끝나면 새 마커로 다시 보정하게 한다.
      Debug.Trace("AutoWalk: Calibration rerun requested for marker (" + markerInfo.x as Int + ", " + markerInfo.y as Int + ")", 1)
      bCalibrationRerunRequested = true
      PositionCustomDstMarker(staticMarker, isLocal, markerInfo.X, markerInfo.Y, PlayerRef.Z)
      return staticMarker
    endif
  endif

  isCalibrating = true
  CustomDestinationMarkerInfo dstInfo = currentDestinationMarkerInfo
  if dstInfo && dstInfo.isLocal != isLocal
    ; 같은 마커인데 판정이 달라졌다(플레이어가 다른 공간으로 이동 등). 이전 결과는 쓸 수 없다.
    Debug.Trace("AutoWalk: Custom marker space changed (isLocal=" + isLocal + "), discarding cached destination.", 1)
    currentDestinationMarkerInfo = None
    dstInfo = None
  endif
  if !dstInfo
    Debug.Trace("AutoWalk: markerInfo = (" + markerInfo.x as Int + ", " + markerInfo.y as Int + ", " + markerInfo.z as Int + ")", 1)
    dstInfo = new CustomDestinationMarkerInfo
    dstInfo.playerMarkerX = markerInfo.X
    dstInfo.playerMarkerY = markerInfo.Y
    dstInfo.playerMarkerZ = PlayerRef.Z
    dstInfo.playerMarkerZProbed = false
    dstInfo.nearestStaticMarkerName = ""
    dstInfo.nearestStaticMarker = None
    dstInfo.nearestStaticMarkerDistance = 0.0
    dstInfo.isLocal = isLocal
  else
    ; Even when reusing an existing cache, always refresh currentDestinationMarkerInfo's
    ; X/Y with the latest marker coordinates.
    ; (After a reload a stale cache may survive, or the marker may have been moved
    ; elsewhere; otherwise X/Y would keep the old values.)
    float markerDist = Math.Sqrt((dstInfo.playerMarkerX - markerInfo.X) * (dstInfo.playerMarkerX - markerInfo.X) + \
                                (dstInfo.playerMarkerY - markerInfo.Y) * (dstInfo.playerMarkerY - markerInfo.Y))
    dstInfo.playerMarkerX = markerInfo.X
    dstInfo.playerMarkerY = markerInfo.Y
    if markerDist > 50.0
      ; The destination X/Y changed, so any previously probed Z is invalid.
      Debug.Trace("AutoWalk: Custom marker position changed, invalidating cached ground Z.", 1)
      dstInfo.playerMarkerZ = PlayerRef.Z
      dstInfo.playerMarkerZProbed = false
      dstInfo.nearestStaticMarker = None
      dstInfo.nearestStaticMarkerDistance = 0.0
      dstInfo.nearestStaticMarkerName = ""
    endif
  endif

  CallFunctionNoWait("CalibrateCustomDestinationMarker", None)
  PositionCustomDstMarker(staticMarker, isLocal, dstInfo.playerMarkerX, dstInfo.playerMarkerY, dstInfo.playerMarkerZ)
  return staticMarker
EndFunction

; 마커 DB(그리드)가 있는 월드스페이스인지.
bool Function IsMarkerDBWorldSpace(WorldSpace ws)
  return ws != None && (ws == WorldSpaceCommonwealth || ws == WorldSpaceFarHarbor || ws == WorldSpaceNukaWorld)
EndFunction

; Pip-Boy 커스텀 마커가 "마커 DB는 없지만 플레이어가 지금 있는 공간"에 찍혔는지.
;   - 실내: 로컬 맵에 찍은 마커. 실내 셀은 월드스페이스가 없으므로 MarkerWorldSpace가 None이다.
;           로컬 맵은 현재 셀만 보여 주므로 마커는 항상 플레이어와 같은 셀에 있다.
;   - 실외: 마커의 월드스페이스가 플레이어의 월드스페이스와 같다(DiamondCity 등의 로컬 맵).
; 플레이어가 없는 공간이면 목적지 마커를 그곳으로 옮길 앵커가 없으므로 지원하지 않는다.
; 주의: 실내에서 월드 맵에 찍은 마커는 MarkerWorldSpace가 Commonwealth 등으로 나오므로 여기 해당하지 않는다.
bool Function IsLocalCustomMarker(SUP_F4SE:SUPReferenceInfo markerInfo)
  if !markerInfo || !markerInfo.exists || IsMarkerDBWorldSpace(markerInfo.MarkerWorldSpace)
    return false
  endif
  if PlayerRef.IsInInterior()
    return markerInfo.MarkerWorldSpace == None
  endif
  return markerInfo.MarkerWorldSpace != None && markerInfo.MarkerWorldSpace == PlayerRef.GetWorldSpace()
EndFunction

; 실내/마커 DB가 없는 월드스페이스용 목적지 마커. ESP에서 PlayerMapMarkerLocal을 채웠으면 그것을,
; 아니면 런타임에 만든 것을 돌려준다(createIfMissing=true일 때만 새로 만든다).
ObjectReference Function GetLocalCustomDstMarker(bool createIfMissing = false)
  if PlayerMapMarkerLocal
    return PlayerMapMarkerLocal
  endif
  if localDstMarkerRef == None && createIfMissing
    if PlayerMapMarkerCommonwealth == None
      Debug.Trace("AutoWalk: ERROR: GetLocalCustomDstMarker: no base marker to copy from.", 1)
      return None
    endif
    ; 기존 목적지 마커와 같은 베이스(XMarkerHeading)로 만든다. Travel 패키지 목적지로 쓰이므로
    ; persistent로 만들고(abForcePersist), 자동 삭제되지 않게 한다(abDeleteWhenAble=false).
    localDstMarkerRef = PlayerRef.PlaceAtMe(PlayerMapMarkerCommonwealth.GetBaseObject(), 1, true, false, false)
    Debug.Trace("AutoWalk: GetLocalCustomDstMarker: created " + localDstMarkerRef, 1)
  endif
  return localDstMarkerRef
EndFunction

; 목적지 정보를 지금 플레이어가 있는 공간에서 써도 되는지.
; 로컬 마커 정보는 만들어진 공간(실내 셀 / 월드스페이스) 안에서만 유효하다. 플레이어가 문을 지나 다른 공간으로
; 가면 같은 좌표가 전혀 다른 곳을 가리키므로 쓰면 안 된다.
; (2026-12-13 로그: Publick Occurrences 안에서 만든 정보가 밖으로 나온 뒤 OnCellChange -> ReRequestGroundZ로
;  재측정되어 목적지 마커가 DiamondCity 월드스페이스의 실내 좌표로 옮겨졌다.)
; 로컬이 아닌 정보(월드스페이스별 고정 마커)는 항상 true.
bool Function IsDestinationInfoInPlayerSpace(CustomDestinationMarkerInfo info)
  if !info || !info.isLocal
    return true
  endif
  if info.localCell
    return PlayerRef.GetParentCell() == info.localCell
  endif
  return info.localWorldSpace != None && !PlayerRef.IsInInterior() && PlayerRef.GetWorldSpace() == info.localWorldSpace
EndFunction

; ref가 실내/마커 DB가 없는 월드스페이스용 목적지 마커인지.
bool Function IsLocalCustomDstMarker(ObjectReference ref)
  return ref != None && ref == GetLocalCustomDstMarker()
EndFunction

; 목적지 마커를 (x, y, z)에 놓는다.
; 월드스페이스별 고정 마커는 SetPosition만으로 충분하지만, 로컬 마커는 다른 셀/월드스페이스에 있을 수
; 있으므로 플레이어를 앵커로 MoveTo한 다음 SetPosition으로 맞춘다. (SetPosition은 공간을 바꾸지 못한다.)
; MoveTo는 오프셋을 줘서 처음부터 목적지에 놓는다. 플레이어 위치를 거쳐 가면 그 순간 도착 판정
; (AutoWalk의 TimerCheckArrival)이 "도착"으로 오인할 수 있다.
Function PositionCustomDstMarker(ObjectReference marker, bool isLocal, float x, float y, float z)
  if marker == None
    return
  endif
  if isLocal
    bool sameSpace = false
    if PlayerRef.IsInInterior()
      sameSpace = marker.GetParentCell() == PlayerRef.GetParentCell()
    else
      sameSpace = marker.GetWorldSpace() == PlayerRef.GetWorldSpace()
    endif
    if !sameSpace
      Debug.Trace("AutoWalk: PositionCustomDstMarker: moving local marker into player's space (cell=" + PlayerRef.GetParentCell() + ", ws=" + WorldSpaceToString(PlayerRef.GetWorldSpace()) + ")", 1)
      marker.MoveTo(PlayerRef, x - PlayerRef.X, y - PlayerRef.Y, z - PlayerRef.Z, false)
    endif
  endif
  marker.SetPosition(x, y, z)
  if isLocal
    ; 놓은 자리를 기억한다(다른 공간에서 출발할 때 쓴다).
    localPinValid = true
    localPinX = x
    localPinY = y
    localPinZ = z
    if PlayerRef.IsInInterior()
      localPinCell = PlayerRef.GetParentCell()
      localPinWorldSpace = None
    else
      localPinCell = None
      localPinWorldSpace = PlayerRef.GetWorldSpace()
    endif
  endif
EndFunction

; 현재 Pip-Boy 커스텀 마커가, 로컬 목적지 마커를 놓아 둔 그 마커인지(좌표와 공간 종류로 대조).
bool Function IsPinnedLocalMarker(SUP_F4SE:SUPReferenceInfo markerInfo)
  if !localPinValid || !markerInfo || !markerInfo.exists || GetLocalCustomDstMarker() == None
    return false
  endif
  if IsMarkerDBWorldSpace(markerInfo.MarkerWorldSpace)
    return false
  endif
  if localPinCell
    if markerInfo.MarkerWorldSpace != None
      return false
    endif
  elseif markerInfo.MarkerWorldSpace != localPinWorldSpace
    return false
  endif
  return Math.Abs(markerInfo.X - localPinX) <= LOCAL_PIN_TOLERANCE && Math.Abs(markerInfo.Y - localPinY) <= LOCAL_PIN_TOLERANCE
EndFunction

bool Function IsPlayerInPinnedSpace()
  if localPinCell
    return PlayerRef.GetParentCell() == localPinCell
  endif
  return localPinWorldSpace != None && !PlayerRef.IsInInterior() && PlayerRef.GetWorldSpace() == localPinWorldSpace
EndFunction

; 지금 목적지 정보가 플레이어가 있는 공간의 것인지. (AutoWalk의 도착 판정용: 다른 공간에 있는 로컬 목적지는
; 좌표만으로 거리를 재면 안 된다.)
bool Function IsCurrentDestinationInPlayerSpace()
  return IsDestinationInfoInPlayerSpace(currentDestinationMarkerInfo)
EndFunction

; Calibrates the custom destination marker by finding the nearest static marker.
; 보정 도중 마커가 바뀐 채로 새 요청이 들어오면(bCalibrationRerunRequested) 새 마커로 다시 보정한다.
Function CalibrateCustomDestinationMarker()
  CalibrateCustomDestinationMarkerOnce()
  while bCalibrationRerunRequested
    bCalibrationRerunRequested = false
    Debug.Trace("AutoWalk: CalibrateCustomDestinationMarker: marker changed during calibration, calibrating again.", 1)
    CalibrateCustomDestinationMarkerOnce()
  endwhile
  isCalibrating = false
EndFunction

; 보정 1회. isCalibrating은 호출자(CalibrateCustomDestinationMarker)가 내린다.
Function CalibrateCustomDestinationMarkerOnce()
  if currentDestinationMarkerInfo && !IsDestinationInfoInPlayerSpace(currentDestinationMarkerInfo)
    Debug.Trace("AutoWalk: CalibrateCustomDestinationMarkerOnce: cached local destination belongs to another space, discarding.", 1)
    currentDestinationMarkerInfo = None
  endif
  if currentDestinationMarkerInfo && (currentDestinationMarkerInfo.nearestStaticMarker || currentDestinationMarkerInfo.isLocal)
    if !SendUpdateCustomDestination()
      SendUpdateCustomDestination(true)
    endif
    return
  endif

  Grid grid = None
  GridCell[] cells = None
  FormList extraList = None

  SUP_F4SE:SUPReferenceInfo markerInfo = SUP_F4SE.GetPlayerMapMarkerInfo()
  if !markerInfo || !markerInfo.exists
    Debug.Trace("AutoWalk: ERROR: Custom Marker disappeared; cannot process.", 1)
    return
  endif

  if IsLocalCustomMarker(markerInfo)
    ; 마커 DB가 없는 공간이다. 가까운 정적 마커를 찾지 않고 마커 좌표 그대로를 목적지로 쓴다.
    ; Z는 일단 플레이어 높이로 두고 SendUpdateCustomDestination에서 navmesh 등으로 보정한다.
    CustomDestinationMarkerInfo localInfo = new CustomDestinationMarkerInfo
    localInfo.playerMarkerX = markerInfo.X
    localInfo.playerMarkerY = markerInfo.Y
    localInfo.playerMarkerZ = PlayerRef.Z
    localInfo.playerMarkerZProbed = false
    localInfo.nearestStaticMarker = None
    localInfo.nearestStaticMarkerName = ""
    localInfo.nearestStaticMarkerDistance = 0.0
    localInfo.isLocal = true
    if PlayerRef.IsInInterior()
      localInfo.localCell = PlayerRef.GetParentCell()
    else
      localInfo.localWorldSpace = PlayerRef.GetWorldSpace()
    endif
    currentDestinationMarkerInfo = localInfo
    Debug.Trace("AutoWalk: CalibrateCustomDestinationMarkerOnce: local custom marker (" + markerInfo.X as Int + ", " + markerInfo.Y as Int + "), skipping static marker search.", 1)
    SendUpdateCustomDestination(true)
    return
  endif

  WorldSpace targetWS = GetCustomMarkerWorldSpace() ; 플레이어가 아니라 마커가 찍힌 월드스페이스 기준
  if targetWS == WorldSpaceCommonwealth
    grid = GridCommonwealth
    cells = GridCellsCommonwealth
    extraList = ExtraMarkerListCommonwealth
  elseif targetWS == WorldSpaceFarHarbor
    grid = GridFarHarbor
    cells = GridCellsFarHarbor
    extraList = ExtraMarkerListFarHarbor
  elseif targetWS == WorldSpaceNukaWorld
    grid = GridNukaWorld
    cells = GridCellsNukaWorld
    extraList = ExtraMarkerListNukaWorld
  endif

  if grid == None
    Debug.Notification("AutoWalk: Please move to the Commonwealth, Far Harbor, or Nuka World worldspace and try again.")
    Debug.Trace("AutoWalk: WorldSpace " + WorldSpaceToString(targetWS) + " is not supported yet.", 1)
    return
  endif

  float startTime = Utility.GetCurrentRealTime()
  int i = 0
  int nearestCellIndex = -1
  ObjectReference nearestMarker = None
  float nearestMarkerDistance = 0.0

  ; 검색 시간을 줄이기 위한 처리 (2026-12-06, 로그 58건 기준 검색에 4~16초, 중앙값 9초가 걸렸고 그동안 캐릭터가 서서 기다렸다):
  ; - ObjectReference/FormList 호출은 하나하나가 프레임에 묶여 느리므로 마커당 호출 수를 줄인다.
  ;   거리는 네이티브(SUP) 대신 Papyrus 안에서 제곱 거리로 비교한다.
  ; - 마커가 든 셀(searchIndexes[0])을 먼저 본 뒤, 이웃 셀은 셀 경계까지의 거리가 이미 찾은 최단 거리보다
  ;   멀면 통째로 건너뛴다. 그 셀 안의 어떤 마커도 더 가까울 수 없기 때문이다.
  float px = markerInfo.x
  float py = markerInfo.y
  float nearestDistSq = 0.0
  int scannedCells = 0
  int skippedCells = 0
  int scannedMarkers = 0
  int notified = 0
  if grid != None
    Int[] searchIndexes = GetSearchCellIndexes(grid, px, py)
    Debug.Trace("AutoWalk: Search indexes for custom marker (" + markerInfo.x + ", " + markerInfo.y + ") in worldspace " + targetWS + ": " + searchIndexes, 1)
    while i < searchIndexes.Length
      int cellIdx = searchIndexes[i]
      ; 격자 가장자리에서는 같은 셀 번호가 여러 번 나올 수 있다. 이미 본 셀은 다시 보지 않는다.
      if cellIdx >= 0 && searchIndexes.Find(cellIdx) < i
        cellIdx = -1
      endif
      if cellIdx >= 0 && nearestMarker != None
        ; 셀 경계는 격자에서 직접 계산한다. (GridCell의 x1/x2/y1/y2는 채워지지 않는 필드라 쓸 수 없다.)
        ; 셀 번호 = 열 + 행 * numCols (GetContainingCellIndex와 같은 규칙)
        int cellCol = cellIdx % grid.numCols
        int cellRow = cellIdx / grid.numCols
        float cxa = grid.worldXStart + cellCol * grid.cellWidth
        float cya = grid.worldYStart + cellRow * grid.cellHeight
        float cx1 = Math.Min(cxa, cxa + grid.cellWidth)
        float cx2 = Math.Max(cxa, cxa + grid.cellWidth)
        float cy1 = Math.Min(cya, cya + grid.cellHeight)
        float cy2 = Math.Max(cya, cya + grid.cellHeight)
        float gapX = Math.Max(Math.Max(cx1 - px, px - cx2), 0.0)
        float gapY = Math.Max(Math.Max(cy1 - py, py - cy2), 0.0)
        if gapX * gapX + gapY * gapY >= nearestDistSq
          skippedCells += 1
          cellIdx = -1
        endif
      endif
      if cellIdx >= 0
        scannedCells += 1
        FormList cellMarkers = cells[cellIdx].markers
        int cellSize = cellMarkers.GetSize()
        int j = 0
        while j < cellSize
          ObjectReference marker = cellMarkers.GetAt(j) as ObjectReference
          ; TODO: Prioritize user markers
          if marker == None
            if notified < 3
              notified += 1
              Debug.Trace("AutoWalk: ERROR: Marker at index " + j + " in cell " + cellIdx + " is None. This may indicate that a mod providing this marker was uninstalled.", 1)
              Debug.Notification("AutoWalk: WARNING: A map marker is missing. This may be due to a mod being uninstalled. Please rebuild the marker database if you encounter issues.")
            endif
          else
            scannedMarkers += 1
            float mdx = marker.GetPositionX() - px
            float mdy = marker.GetPositionY() - py
            float distSq = mdx * mdx + mdy * mdy
            if nearestMarker == None || distSq < nearestDistSq
              nearestMarker = marker
              nearestDistSq = distSq
              nearestCellIndex = cellIdx
            endif
          endif
          j += 1
        endwhile
      endif
      i += 1
    endwhile
  endif
  float gridSearchTime = Utility.GetCurrentRealTime() - startTime

  int extraSize = 0
  if extraList != None
    extraSize = extraList.GetSize()
  endif
  i = 0
  while i < extraSize
    ObjectReference marker = extraList.GetAt(i) as ObjectReference
    if marker && marker.GetWorldSpace() == targetWS
      float mdx = marker.GetPositionX() - px
      float mdy = marker.GetPositionY() - py
      float distSq = mdx * mdx + mdy * mdy
      if nearestMarker == None || distSq < nearestDistSq
        nearestMarker = marker
        nearestDistSq = distSq
        nearestCellIndex = -1 ; Extra markers are not in grid cells
      endif
    endif
    i += 1
  endwhile
  nearestMarkerDistance = Math.sqrt(nearestDistSq)

  Debug.Trace("AutoWalk: Search detail: grid=" + gridSearchTime + "s (cells scanned=" + scannedCells + ", skipped=" + skippedCells + ", markers=" + scannedMarkers + "), extra markers=" + extraSize, 1)
  Debug.Trace("AutoWalk: Search took " + (Utility.GetCurrentRealTime() - startTime) + " seconds.", 1)
  if nearestMarker
    Debug.Trace("AutoWalk: Found nearest marker [" + GardenOfEden.IntToHex(nearestMarker.GetFormId(), true) + "][" + GardenOfEden2.GetFormTypeAsString(nearestMarker as Form) + "] dist=" + nearestMarkerDistance + " found index=" + nearestCellIndex, 1)

    CustomDestinationMarkerInfo dstInfo = new CustomDestinationMarkerInfo
    dstInfo.playerMarkerX = markerInfo.X
    dstInfo.playerMarkerY = markerInfo.Y
    dstInfo.playerMarkerZ = nearestMarker.Z

    float[] fix = GetMarkerFix(nearestMarker)
    if fix && fix.Length > 2
      dstInfo.nearestStaticMarkerFixX = fix[0]
      dstInfo.nearestStaticMarkerFixY = fix[1]
      dstInfo.nearestStaticMarkerFixZ = fix[2]
      dstInfo.nearestStaticMarkerHasFix = true
      dstInfo.playerMarkerZProbed = true
      Debug.Trace("AutoWalk: nearestStaticMarkerHasFix=" + dstInfo.nearestStaticMarkerHasFix, 1)
    endif

    String name
    UserMapMarker umk = LoadUserMapMarkerInfo(nearestMarker)
    ; if it's a user map marker, use its custom name
    if umk
      name = umk.name
    endif
    if !name
      name = SUP_F4SE.MapMarkerGetName(nearestMarker)
    endif

    dstInfo.nearestStaticMarkerName = name
    dstInfo.nearestStaticMarker = nearestMarker
    dstInfo.nearestStaticMarkerDistance = nearestMarkerDistance
    currentDestinationMarkerInfo = dstInfo
    SendUpdateCustomDestination(true)
  else
    Debug.Trace("AutoWalk: ERROR: No grid cell or extra marker found for (" + markerInfo.x + ", " + markerInfo.y + ")", 1)
  endif
EndFunction

; Sends the custom event to update the custom destination marker.
; skipProbe=true: 호출자가 이미 지면 Z를 측정해 반영했으므로 GetGroundZ를 다시 부르지 않는다.
;                 (ReRequestGroundZ → 여기 → GetGroundZ로 RayCast가 두 번 실행되던 중복 제거)
bool Function SendUpdateCustomDestination(bool fallbackDraft = false, bool skipProbe = false)
  ; 지면 측정(GetGroundZ)은 수 초 걸리고 그동안 다른 이벤트가 끼어들 수 있으므로,
  ; 시작 시점의 목적지 정보를 잡아 두고 끝난 뒤에도 같은 목적지인지 확인한다.
  CustomDestinationMarkerInfo info = currentDestinationMarkerInfo
  if info
    if !IsDestinationInfoInPlayerSpace(info)
      Debug.Trace("AutoWalk: SendUpdateCustomDestination: local destination belongs to another space, not sending.", 1)
      return true
    endif
    if skipProbe
      Debug.Trace("AutoWalk: SendUpdateCustomDestination: probe skipped (caller already measured), Z=" + info.playerMarkerZ, 1)
    elseif info.playerMarkerZProbed == false
      Debug.Trace("AutoWalk: Determining ground height for custom destination marker...", 1)
      ; 실내에서는 위층 navmesh에 붙지 않도록 프로브를 높이 띄우지 않고 플레이어 높이 근처에서 찾는다.
      float probeLift = 1000.0
      if info.isLocal && PlayerRef.IsInInterior()
        probeLift = 64.0
      endif
      float groundZ = GetGroundZ(info.playerMarkerX, info.playerMarkerY, info.playerMarkerZ, probeLift)
      if info != currentDestinationMarkerInfo
        ; 측정 중에 유저가 마커를 새로 찍었다(OnPlayerMapMarkerStateChange가 정보를 비움).
        ; 이전 마커의 결과를 보내면 목적지와 Pip-Boy 마커가 이전 위치로 되돌아가므로 버린다.
        Debug.Trace("AutoWalk: SendUpdateCustomDestination: destination changed during probe, discarding.", 1)
        return true
      endif
      if IsValidZ(groundZ)
        if info.isLocal && lastGroundProbeMode == GROUND_PROBE_NAVMESH && lastGroundProbeNavmeshDriftXY > LOCAL_NAVMESH_MAX_DRIFT
          ; 마커 근처에 navmesh가 없어 먼 곳의 navmesh에 붙었다. 그 높이는 믿을 수 없으므로 플레이어 높이를 유지한다.
          Debug.Trace("AutoWalk: SendUpdateCustomDestination: navmesh snap drifted " + lastGroundProbeNavmeshDriftXY + " units, keeping Z=" + info.playerMarkerZ + " (ignored " + groundZ + ")", 1)
        else
          info.playerMarkerZ = groundZ
        endif
      endif
      if !IsDestinationInfoInPlayerSpace(info)
        ; 측정하는 사이 플레이어가 다른 공간으로 넘어갔다.
        Debug.Trace("AutoWalk: SendUpdateCustomDestination: player left the destination's space during probe, not sending.", 1)
        return true
      endif
    else
      Debug.Trace("AutoWalk: Ground height for custom destination marker already probed: Z=" + info.playerMarkerZ, 1)
    endif
    Var[] args = new Var[1]
    args[0] = info
    SendCustomEvent("UpdateCustomDestination", args)
    return true
  endif
  return false
EndFunction

; Loads marker fix data from JSON, if available.
;
; 조회는 마커의 "정의(출처) 플러그인"(GardenOfEden2.LookupPluginNameByForm) 기준으로 한다.
; 예전에는 "충돌 승자 플러그인"(GetLastOverridePluginFile)을 썼지만, 목적지 마커를 나중에
; override하는 모드가 등장하면 승자가 바뀌어 픽스를 못 찾는 문제(future proof 하지 않음)가 있었다.
; 출처 플러그인은 override와 무관하게 불변이라 이 문제가 없다.
;
; 지원 출처 플러그인: Fallout4.esm, DLCCoast.esm(Far Harbor), DLCNukaWorld.esm(Nuka World).
; 그 외 출처(모드가 추가한 마커 등)는 지원하지 않으며 None을 반환한다.
float[] Function GetMarkerFix(ObjectReference marker)
  string pluginFile = GardenOfEden2.LookupPluginNameByForm(marker)
  if pluginFile != "Fallout4.esm" && pluginFile != "DLCCoast.esm" && pluginFile != "DLCNukaWorld.esm"
    return None
  endif
  string formIdStr = MarkerFormIdHexStr(marker.GetFormId())
  string fileName = "Data/Mors Auto Walk/MarkerFix_" + pluginFile + ".json"
  Debug.Trace("AutoWalk: GetMarkerFix: Searching for marker fix for [" + formIdStr + "](" + marker + "), sourcePlugin=" + pluginFile, 1)

  SUP_F4SE:JSONValue[] fix = SUP_F4SE.JSONGetValueArray(fileName, formIdStr + "_position", 0)
  Debug.Trace("AutoWalk: GetMarkerFix: " + fix, 1)
  if fix && fix.Length > 2
    float[] ret = new Float[3]
    ret[0] = fix[0].JSONfValue
    ret[1] = fix[1].JSONfValue
    ret[2] = fix[2].JSONfValue
    return ret
  endif

  ; To save a fix, you could use: (키는 소문자 hex + "_position"/"_name" 규칙)
  ; SUP_F4SE.JSONClearKey(fileName, formIdStr + "_position", 0)
  ; SUP_F4SE.JSONAppendValueFloat(fileName, formIdStr + "_position", marker.X , 0)
  ; SUP_F4SE.JSONAppendValueFloat(fileName, formIdStr + "_position", marker.Y , 0)
  ; SUP_F4SE.JSONAppendValueFloat(fileName, formIdStr + "_position", marker.Z , 0)
  return None
EndFunction

; ==================================
; === USER MAP MARKER MANAGEMENT ===
; ==================================

struct UserMapMarker
  String name
  float X
  float Y
  float Z
EndStruct

; UserMarker_<WorldSpace>.json 루트를 한 번에 읽어 메모리에 올린 엔트리.
; key는 조회 시 대소문자 문제를 없애기 위해 소문자로 정규화해 둔다.
Struct UserMarkerJsonEntry
  String jsonKey
  String sValue
  float fValue
EndStruct

bool gDisplayUserMarkers = false

; Returns the spare and used user marker lists for the given worldspace.
FormList[] Function GetUserMapMarkerLists(WorldSpace ws)
  FormList[] ret = new FormList[2]
  FormList spareList = None
  FormList usedList = None
  ; TODO: DiamondCity, GoodNeighbor, SanctuaryHillsWorld
  if ws == WorldSpaceCommonwealth
    spareList = UserMarkerListCommonwealth
    usedList = UsedUserMarkerListCommonwealth
  elseif ws == WorldSpaceFarHarbor
    spareList = UserMarkerListFarHarbor
    usedList = UsedUserMarkerListFarHarbor
  elseif ws == WorldSpaceNukaWorld
    spareList = UserMarkerListNukaWorld
    usedList = UsedUserMarkerListNukaWorld
  endif
  ret[0] = spareList
  ret[1] = usedList
  return ret
EndFunction

; Returns an unused user map marker ObjectReference for the given worldspace.
ObjectReference Function GetUnusedUserMapMarker(WorldSpace ws)
  FormList[] lists = GetUserMapMarkerLists(ws)
  FormList spareList = lists[0]
  FormList usedList = lists[1]

  if spareList == None
    String noti = "AutoWalk: No spare user map markers for " + WorldSpaceToString(ws) + "."
    Debug.Notification(noti)
    Debug.Trace(noti, 1)
    return None
  endif

  int i = 0
  while i < spareList.GetSize()
    Form f = spareList.GetAt(i)
    if usedList.Find(f) < 0
      return f as ObjectReference
    endif
    i += 1
  endwhile

  String noti = "AutoWalk: No more spare user map markers for " + WorldSpaceToString(ws) + "."
  Debug.Notification(noti)
  Debug.Trace(noti, 1)
  return None
EndFunction

; Marks a user map marker as used in the used list for the given worldspace.
Function SetUserMapMarkerUsed(WorldSpace ws, ObjectReference marker)
  FormList[] lists = GetUserMapMarkerLists(ws)
  FormList usedList = lists[1]
  if usedList
    usedList.AddForm(marker)
  endif
EndFunction

; Sets the value for a user map marker slot in the MCM.
Function SetMcmUserMapMarkerSlot(int idx, string value)
  if idx == 0
    markerSlot0 = value
  elseif idx == 1
    markerSlot1 = value
  elseif idx == 2
    markerSlot2 = value
  elseif idx == 3
    markerSlot3 = value
  elseif idx == 4
    markerSlot4 = value
  elseif idx == 5
    markerSlot5 = value
  elseif idx == 6
    markerSlot6 = value
  elseif idx == 7
    markerSlot7 = value
  elseif idx == 8
    markerSlot8 = value
  elseif idx == 9
    markerSlot9 = value
  elseif idx == 10
    markerSlot10 = value
  elseif idx == 11
    markerSlot11 = value
  elseif idx == 12
    markerSlot12 = value
  elseif idx == 13
    markerSlot13 = value
  elseif idx == 14
    markerSlot14 = value
  elseif idx == 15
    markerSlot15 = value
  elseif idx == 16
    markerSlot16 = value
  elseif idx == 17
    markerSlot17 = value
  elseif idx == 18
    markerSlot18 = value
  elseif idx == 19
    markerSlot19 = value
  elseif idx == 20
    markerSlot20 = value
  elseif idx == 21
    markerSlot21 = value
  elseif idx == 22
    markerSlot22 = value
  elseif idx == 23
    markerSlot23 = value
  elseif idx == 24
    markerSlot24 = value
  elseif idx == 25
    markerSlot25 = value
  elseif idx == 26
    markerSlot26 = value
  elseif idx == 27
    markerSlot27 = value
  elseif idx == 28
    markerSlot28 = value
  elseif idx == 29
    markerSlot29 = value
  endif
EndFunction

; Gets the value for a user map marker slot in the MCM.
String Function GetMcmUserMapMarkerSlot(int idx)
  if idx == 0
    return markerSlot0
  elseif idx == 1
    return markerSlot1
  elseif idx == 2
    return markerSlot2
  elseif idx == 3
    return markerSlot3
  elseif idx == 4
    return markerSlot4
  elseif idx == 5
    return markerSlot5
  elseif idx == 6
    return markerSlot6
  elseif idx == 7
    return markerSlot7
  elseif idx == 8
    return markerSlot8
  elseif idx == 9
    return markerSlot9
  elseif idx == 10
    return markerSlot10
  elseif idx == 11
    return markerSlot11
  elseif idx == 12
    return markerSlot12
  elseif idx == 13
    return markerSlot13
  elseif idx == 14
    return markerSlot14
  elseif idx == 15
    return markerSlot15
  elseif idx == 16
    return markerSlot16
  elseif idx == 17
    return markerSlot17
  elseif idx == 18
    return markerSlot18
  elseif idx == 19
    return markerSlot19
  elseif idx == 20
    return markerSlot20
  elseif idx == 21
    return markerSlot21
  elseif idx == 22
    return markerSlot22
  elseif idx == 23
    return markerSlot23
  elseif idx == 24
    return markerSlot24
  elseif idx == 25
    return markerSlot25
  elseif idx == 26
    return markerSlot26
  elseif idx == 27
    return markerSlot27
  elseif idx == 28
    return markerSlot28
  elseif idx == 29
    return markerSlot29
  endif
  return ""
EndFunction

; Returns the number of user map marker slots in the MCM.
int Function GetMcmUserMapMarkerSlotCount()
  return 30
EndFunction


; Saves the name for a user map marker to a JSON file.
Function SaveUserMapMarkerInfo(ObjectReference marker, String name)
  string formIdStr = MarkerFormIdHexStr(marker.GetFormId())
  string worldSpaceStr = WorldSpaceToString(marker.GetWorldSpace())
  string fileName = "Data/Mors Auto Walk/UserMarker_" + worldSpaceStr + ".json"
  int rc = SUP_F4SE.JSONSetValueString(fileName, formIdStr + "_name", name, 0)
  ; SUP_F4SE.JSONAppendValueFloat does not work
  rc = SUP_F4SE.JSONSetValueFloat(fileName, formIdStr + "_x", marker.x, 0) 
  rc = SUP_F4SE.JSONSetValueFloat(fileName, formIdStr + "_y", marker.y, 0)
  rc = SUP_F4SE.JSONSetValueFloat(fileName, formIdStr + "_z", marker.z, 0)
EndFunction

; 지정한 월드스페이스의 사용자 마커 JSON 루트를 1회 읽어 메모리에 올린다.
; 예전에는 마커마다 JSONGetValue를 4회씩 호출해 파일 I/O가 반복되었고, 마커가 9개일 때 수 초가 걸려
; 로드 직후 Pip-Boy 지도에 ESP 기본 이름이 잠깐 보였다. 루트를 한 번 읽고 메모리에서 조회하면
; JSON 호출이 (마커수 * 4)회 -> 월드스페이스당 1회로 줄어든다.
UserMarkerJsonEntry[] Function LoadUserMapMarkerEntries(WorldSpace ws)
  string worldSpaceStr = WorldSpaceToString(ws)
  string fileName = "Data/Mors Auto Walk/UserMarker_" + worldSpaceStr + ".json"
  SUP_F4SE:JSONValue[] raw = SUP_F4SE.JSONGetValueArray(fileName, "", 0)
  if !raw
    Debug.Trace("AutoWalk: LoadUserMapMarkerEntries(" + worldSpaceStr + "): no entries in " + fileName, 1)
    return None
  endif
  UserMarkerJsonEntry[] ret = new UserMarkerJsonEntry[raw.Length]
  int i = 0
  while i < raw.Length
    UserMarkerJsonEntry entry = new UserMarkerJsonEntry
    SUP_F4SE:JSONValue rawVal = raw[i]
    if rawVal
      entry.jsonKey = GardenOfEden.ToLowerStr(rawVal.JSONkey)
      entry.sValue = rawVal.JSONsValue
      entry.fValue = rawVal.JSONfValue
    endif
    ret[i] = entry
    i += 1
  endwhile
  Debug.Trace("AutoWalk: LoadUserMapMarkerEntries(" + worldSpaceStr + "): loaded " + ret.Length + " keys from " + fileName, 1)
  return ret
EndFunction

; 메모리에 올린 JSON 엔트리에서 지정한 폼ID의 이름/좌표를 찾는다.
; 예전에는 마커마다 엔트리 전체를 스크립트 루프로 훑었다(마커 62개 x 엔트리 40개 x 로드당 2회).
; Papyrus 루프는 프레임 예산에 묶여 매우 느려서 마커 하나에 약 0.1초, 로드 후 복원 전체에 20초 가까이 걸렸다.
; 네이티브 검색(FindStruct)으로 키를 바로 찾는다.
UserMapMarker Function FindUserMapMarker(UserMarkerJsonEntry[] entries, string formIdStr)
  if !entries
    return None
  endif
  string prefix = GardenOfEden.ToLowerStr(formIdStr)
  int nameIdx = entries.FindStruct("jsonKey", prefix + "_name")
  if nameIdx < 0
    return None
  endif
  string markerName = entries[nameIdx].sValue
  if markerName == ""
    return None
  endif
  float xVal = 0.0
  float yVal = 0.0
  float zVal = 0.0
  int idx = entries.FindStruct("jsonKey", prefix + "_x")
  if idx >= 0
    xVal = entries[idx].fValue
  endif
  idx = entries.FindStruct("jsonKey", prefix + "_y")
  if idx >= 0
    yVal = entries[idx].fValue
  endif
  idx = entries.FindStruct("jsonKey", prefix + "_z")
  if idx >= 0
    zVal = entries[idx].fValue
  endif
  if xVal == 0.0 && yVal == 0.0 && zVal == 0.0
    return None
  endif
  UserMapMarker ret = new UserMapMarker
  ret.name = markerName
  ret.X = xVal
  ret.Y = yVal
  ret.Z = zVal
  return ret
EndFunction

; 루트에서 읽은 엔트리가 실제로 키를 채워 주는지 확인한다.
; (예상 밖 동작이면 기존 방식으로 폴백해 사용자 마커 정보를 잃지 않도록 한다.)
bool Function AreUserMarkerEntriesUsable(UserMarkerJsonEntry[] entries)
  if !entries
    return false
  endif
  int i = 0
  while i < entries.Length
    UserMarkerJsonEntry entry = entries[i]
    if entry && entry.jsonKey != ""
      return true
    endif
    i += 1
  endwhile
  return false
EndFunction

; 단일 마커용 함수. 루트 읽기가 가능하면 JSON을 1회만 읽는다.
UserMapMarker Function LoadUserMapMarkerInfo(ObjectReference marker)
  if !marker
    return None
  endif
  UserMarkerJsonEntry[] entries = LoadUserMapMarkerEntries(marker.GetWorldSpace())
  if AreUserMarkerEntriesUsable(entries)
    return FindUserMapMarker(entries, MarkerFormIdHexStr(marker.GetFormId()))
  endif
  return LoadUserMapMarkerInfoLegacy(marker)
EndFunction

; 기존 방식(키마다 JSONGetValue 호출). 루트 읽기를 사용할 수 없을 때의 폴백 전용이다.
UserMapMarker Function LoadUserMapMarkerInfoLegacy(ObjectReference marker)
  string formIdStr = MarkerFormIdHexStr(marker.GetFormId())
  string worldSpaceStr = WorldSpaceToString(marker.GetWorldSpace())
  string fileName = "Data/Mors Auto Walk/UserMarker_" + worldSpaceStr + ".json"
  string keyStr = formIdStr + "_name"
  SUP_F4SE:JSONValue jsval = SUP_F4SE.JSONGetValue(fileName, keyStr, 0)
  if !jsval || jsval.JSONsValue == ""
    return None
  endif
  SUP_F4SE:JSONValue jsX = SUP_F4SE.JSONGetValue(fileName, formIdStr + "_x", 0)
  SUP_F4SE:JSONValue jsY = SUP_F4SE.JSONGetValue(fileName, formIdStr + "_y", 0)
  SUP_F4SE:JSONValue jsZ = SUP_F4SE.JSONGetValue(fileName, formIdStr + "_z", 0)
  if !jsX || !jsY || !jsZ || (jsX.JSONfValue == 0.0 && jsY.JSONfValue == 0.0 && jsZ.JSONfValue == 0.0)
    return None
  endif
  UserMapMarker ret = new UserMapMarker
  ret.name = jsval.JSONsValue
  ret.X = jsX.JSONfValue
  ret.Y = jsY.JSONfValue
  ret.Z = jsZ.JSONfValue
  return ret
EndFunction

Function AddUserMapMarker(string markerName)
  WorldSpace ws
  ws = Game.GetPlayer().GetWorldSpace()
 ; Check player is not in an in-door cell
  if ws == None || (ws != WorldSpaceCommonwealth && ws != WorldSpaceFarHarbor && ws != WorldSpaceNukaWorld)
    Debug.Notification("AutoWalk: Cannot add user map marker while indoors.")
    return
  endif

  ws = GetPlayerWorldSpace()
  GridCell cell_ = GetContainingGridCell(PlayerRef.x, PlayerRef.y, ws)
  ObjectReference spareMarker = GetUnusedUserMapMarker(ws)

  if spareMarker
    SetUserMapMarkerUsed(ws, spareMarker)
    spareMarker.SetPosition(PlayerRef.x, PlayerRef.y, PlayerRef.z)
    ApplyUserMapMarkerName(spareMarker, markerName)
    SaveUserMapMarkerInfo(spareMarker, markerName)
    cell_.markers.AddForm(spareMarker)
    if gDisplayUserMarkers
      spareMarker.Enable()
    else
      spareMarker.Disable()
    endif
    Debug.Notification("AutoWalk: New user map marker added: " + SUP_F4SE.MapMarkerGetName(spareMarker))
  else
    Debug.Notification("AutoWalk: Unable to add new user map marker; no spare markers available.")
  endif
EndFunction

; Deletes the name for a user map marker from the JSON file.
Function RemoveUserMapMarker(ObjectReference marker)
  string formIdStr = MarkerFormIdHexStr(marker.GetFormId())
  string worldSpaceStr = WorldSpaceToString(marker.GetWorldSpace())
  string fileName = "Data/Mors Auto Walk/UserMarker_" + worldSpaceStr + ".json"
  string keyStr = formIdStr + "_name"
  SUP_F4SE.JSONSetValueString(fileName, formIdStr + "_name", "", 0)
  SUP_F4SE.JSONSetValueFloat(fileName, formIdStr + "_x", 0.0, 0)
  SUP_F4SE.JSONSetValueFloat(fileName, formIdStr + "_y", 0.0, 0)
  SUP_F4SE.JSONSetValueFloat(fileName, formIdStr + "_z", 0.0, 0)
  Debug.Trace("AutoWalk: Removed user map marker info for [" + formIdStr + "] from JSON.", 1)
  ; Note: SUP_F4SE.JSONEraseKey(fileName, keyStr, 0) causes crash-to-desktop (CtoD)
EndFunction

GridCell Function GetContainingGridCell(float x, float y, WorldSpace ws)
  GridCell[] cells = None
  int index = -1
  if ws == WorldSpaceCommonwealth
    cells = GridCellsCommonwealth
    index = GetContainingCellIndex(GridCommonwealth, x, y)
  elseif ws == WorldSpaceFarHarbor
    cells = GridCellsFarHarbor
    index = GetContainingCellIndex(GridFarHarbor, x, y)
  elseif ws == WorldSpaceNukaWorld
    cells = GridCellsNukaWorld
    index = GetContainingCellIndex(GridNukaWorld, x, y)
  endif
  if index >= 0 && index < cells.Length
    return cells[index]
  endif
  return None
EndFunction

; 사용자 마커의 런타임 이름을 적용한다.
;
; [확인된 엔진 동작 - Pip-Boy 지도 라벨]
;  - 지도 라벨은 "월드가 만들어지는 시점"(로드 직후, Papyrus 로드 이벤트보다 먼저)에 마커별 이름으로
;    확정되고, 그 뒤로는 어떤 방법으로도 갱신되지 않는다. 아래는 모두 실측으로 실패한 방법들이다.
;      MapMarkerSetName / SetDisplayName / RefreshPipBoyMenuData / RefreshMenu /
;      Disable+Enable / AddToMap(true) / Reset()
;  - 따라서 메인메뉴 경유 로드에서는 ESP 기본 이름(UserMarker N)이 지도에 남는다.
;    인게임 로드(ESC - LOAD)는 플러그인 데이터를 다시 읽지 않아 우리가 적용한 런타임 이름이 살아 있는
;    상태로 월드가 만들어지므로 커스텀 이름이 지도에 표시된다.
;  - MapMarkerSetName / SetDisplayName 값은 세이브에 저장되지 않는다(로드 후 ESP 기본값으로 돌아감).
; 그래서 이름은 "런타임 참조 이름"으로만 적용하고, 이 이름을 사용하는 모드 자체 UI(대상 선택 목록 등)에서는
; 항상 커스텀 이름이 보이도록 한다.
Function ApplyUserMapMarkerName(ObjectReference marker, string name)
  if !marker
    return
  endif
  bool setNameOk = SUP_F4SE.MapMarkerSetName(marker, name)
  ; 다른 시스템(모드 UI, 콘솔 등)이 참조 이름을 읽을 때 커스텀 이름이 보이도록 DisplayName도 함께 설정한다.
  ; (Pip-Boy 지도 라벨에는 영향이 없다.)
  GardenOfEden2.SetDisplayName(marker, name)
  Debug.Trace("AutoWalk: ApplyUserMapMarkerName: [" + MarkerFormIdHexStr(marker.GetFormId()) + "] request='" + name + "' setOk=" + setNameOk + " readback='" + SUP_F4SE.MapMarkerGetName(marker) + "'", 1)
EndFunction

; 이름이 이미 같으면 아무것도 하지 않는다(리스트 복원처럼 대부분 변화가 없는 일괄 처리용).
Function ApplyUserMapMarkerNameIfChanged(ObjectReference marker, string name)
  if !marker
    return
  endif
  if SUP_F4SE.MapMarkerGetName(marker) == name
    return
  endif
  ApplyUserMapMarkerName(marker, name)
EndFunction

; 사용자 마커에 설정한 커스텀 DisplayName을 제거한다(참조 기본 이름으로 되돌림).
Function ClearUserMapMarkerName(ObjectReference marker)
  if !marker
    return
  endif
  GardenOfEden2.SetDisplayName(marker, "")
EndFunction

; Pip-Boy 지도 데이터 갱신 요청은 제거했다.
; GardenOfEden3.RefreshPipBoyMenuData()는 "메뉴는 항상 갱신되므로 시각적 효과가 없다"고 문서화되어 있고,
; 실제로 사용자 마커 이름 변경 후 지도 라벨 갱신에 아무 효과가 없었다(실측).
; 지도 라벨은 월드 생성 시점에 확정되므로 런타임 요청으로는 바꿀 수 없다.

; 로드 직후, Pip-Boy 지도가 "ESP 기본 이름"으로 굳기 전에 사용자 마커 이름만 빠르게 다시 적용한다.
; 지도 라벨은 마커가 지도 데이터에 등록되는 시점의 이름으로 표시되므로, 로드 후 최대한 빨리
; 이름을 설정해야 지도를 열었을 때 커스텀 이름이 보인다.
; (리스트 재구성/좌표/그리드 DB 갱신은 느리므로 뒤에서 RefreshUserMapMarkerUsedList가 담당한다.)
Function ApplyAllUserMapMarkerNames()
  ApplyUserMapMarkerNamesForWorld(WorldSpaceCommonwealth)
  ApplyUserMapMarkerNamesForWorld(WorldSpaceFarHarbor)
  ApplyUserMapMarkerNamesForWorld(WorldSpaceNukaWorld)
EndFunction

; 지정한 월드스페이스의 사용자 마커 이름만 JSON에서 읽어 적용한다(좌표/리스트는 건드리지 않는다).
Function ApplyUserMapMarkerNamesForWorld(WorldSpace ws)
  ApplyUserMapMarkerNamesWithEntries(ws, LoadUserMapMarkerEntries(ws))
EndFunction

; 이미 읽어 둔 JSON 엔트리로 이름을 적용한다.
Function ApplyUserMapMarkerNamesWithEntries(WorldSpace ws, UserMarkerJsonEntry[] entries)
  FormList[] lists = GetUserMapMarkerLists(ws)
  FormList spareList = lists[0]
  if !spareList
    return
  endif
  if !AreUserMarkerEntriesUsable(entries)
    return
  endif
  int count = spareList.GetSize()
  int i = 0
  while i < count
    ObjectReference marker = spareList.GetAt(i) as ObjectReference
    if marker
      UserMapMarker umk = FindUserMapMarker(entries, MarkerFormIdHexStr(marker.GetFormId()))
      if umk
        ApplyUserMapMarkerName(marker, umk.name)
      endif
    endif
    i += 1
  endwhile
  Debug.Trace("AutoWalk: ApplyUserMapMarkerNamesForWorld(" + WorldSpaceToString(ws) + "): applied user map marker names.", 1)
EndFunction

; 모든 지원 월드스페이스(Commonwealth/FarHarbor/NukaWorld)의 사용자 마커 리스트를 복원한다.
; 예전에는 플레이어의 "현재" 월드스페이스만 복원했기 때문에 Diamond City/GoodNeighbor/실내에서
; 로드하면 복원이 통째로 스킵되어 ESP 기본 이름이 지도에 남았다. 로드 시에는 항상 전부 복원한다.
Function RefreshUserMapMarkerUsedList()
  bool deep = bUserMarkerDeepRefreshPending
  RefreshUserMapMarkerUsedListWithEntries(WorldSpaceCommonwealth, LoadUserMapMarkerEntries(WorldSpaceCommonwealth), deep)
  RefreshUserMapMarkerUsedListWithEntries(WorldSpaceFarHarbor, LoadUserMapMarkerEntries(WorldSpaceFarHarbor), deep)
  RefreshUserMapMarkerUsedListWithEntries(WorldSpaceNukaWorld, LoadUserMapMarkerEntries(WorldSpaceNukaWorld), deep)
  if deep
    bUserMarkerDeepRefreshPending = false
  endif
EndFunction

; 지정한 월드스페이스의 사용자 마커를 JSON에서 복원한다.
Function RefreshUserMapMarkerUsedListForWorld(WorldSpace ws)
  RefreshUserMapMarkerUsedListWithEntries(ws, LoadUserMapMarkerEntries(ws), bUserMarkerDeepRefreshPending)
EndFunction

; 이미 읽어 둔 JSON 엔트리로 사용자 마커(usedList / 좌표 / 이름 / 그리드 DB / 표시 상태)를 복원한다.
;
; 예전에는 호출될 때마다 usedList를 통째로 비우고(그리드에서 제거 + Disable) 전부 다시 넣었다.
; SetPosition/Disable/Enable은 프레임을 기다리는 호출이라 변화가 없어도 매번 10초 가까이 걸렸고,
; 그동안 로드 직후의 단축키 처리(목적지 보정 등)가 MarkerDB 락을 번갈아 기다리느라 수 초씩 늦어졌다.
; 이제 JSON과 현재 상태를 비교해서 달라진 것만 고친다(변화가 없으면 조회만 하고 끝난다).
;
; deep: 미사용 마커(JSON에 없고 usedList에도 없음)까지 그리드 DB에서 확인/제거한다.
;       DB를 다시 지은 직후에만 필요하다(bUserMarkerDeepRefreshPending).
; NOTE: usedList 순서는 예전(spareList 순서)과 달리 추가된 순서로 유지된다.
;       MCM 슬롯은 RefreshUserMapMarkersForMCM이 usedList 순서대로 다시 채우므로 서로 어긋나지 않는다.
Function RefreshUserMapMarkerUsedListWithEntries(WorldSpace ws, UserMarkerJsonEntry[] entries, bool deep = false)
  Debug.Trace("AutoWalk: RefreshUserMapMarkerUsedListForWorld(" + WorldSpaceToString(ws) + ") called...", 1)
  FormList[] lists = GetUserMapMarkerLists(ws)
  FormList spareList = lists[0]
  FormList usedList = lists[1]
  if !spareList || !usedList
    Debug.Trace("AutoWalk: RefreshUserMapMarkerUsedListForWorld: unsupported worldspace " + WorldSpaceToString(ws) + ", skipping.", 1)
    return
  endif
  int count = spareList.GetSize()
  Debug.Trace("AutoWalk: RefreshUserMapMarkerUsedListForWorld(" + WorldSpaceToString(ws) + "): spareList size=" + count + ", usedList size=" + usedList.GetSize() + ", deep=" + deep, 1)

  bool entriesUsable = AreUserMarkerEntriesUsable(entries)
  int changes = 0
  int i = 0
  while i < count
    ObjectReference marker = spareList.GetAt(i) as ObjectReference
    if marker
      UserMapMarker umk
      if entriesUsable
        umk = FindUserMapMarker(entries, MarkerFormIdHexStr(marker.GetFormId()))
      else
        umk = LoadUserMapMarkerInfoLegacy(marker)
      endif
      bool wasUsed = usedList.HasForm(marker)
      if umk
        ; --- JSON에 있는 마커: 사용 중이어야 한다 ---
        float curX = marker.x
        float curY = marker.y
        if Math.Abs(curX - umk.X) > 1.0 || Math.Abs(curY - umk.Y) > 1.0 || Math.Abs(marker.z - umk.Z) > 1.0
          ; 위치가 다르다(다른 세이브에서 옮겼거나 처음 복원). 이전 위치의 그리드 셀에서 먼저 뺀다.
          GridCell oldCell = GetContainingGridCell(curX, curY, ws)
          if oldCell && oldCell.markers.HasForm(marker)
            oldCell.markers.RemoveAddedForm(marker)
          endif
          marker.SetPosition(umk.X, umk.Y, umk.Z)
          changes += 1
          Debug.Trace("AutoWalk: RefreshUserMapMarkerUsedListForWorld: moved marker " + GardenOfEden.IntToHex(marker.GetFormId()) + " to (" + umk.X as Int + ", " + umk.Y as Int + ", " + umk.Z as Int + ")", 1)
        endif
        ApplyUserMapMarkerNameIfChanged(marker, umk.name)
        if !wasUsed
          usedList.AddForm(marker)
          changes += 1
          Debug.Trace("AutoWalk: RefreshUserMapMarkerUsedListForWorld: added marker " + GardenOfEden.IntToHex(marker.GetFormId()) + " with name " + umk.name + " to used list", 1)
        endif
        GridCell cell_ = GetContainingGridCell(umk.X, umk.Y, ws)
        if cell_ && !cell_.markers.HasForm(marker)
          cell_.markers.AddForm(marker)
          changes += 1
          Debug.Trace("AutoWalk: RefreshUserMapMarkerUsedListForWorld: added marker " + GardenOfEden.IntToHex(marker.GetFormId()) + " to grid database", 1)
        endif
        bool isDisabled = marker.IsDisabled()
        if gDisplayUserMarkers && isDisabled
          marker.Enable()
        elseif !gDisplayUserMarkers && !isDisabled
          marker.Disable()
        endif
      else
        ; --- JSON에 없는 마커: 미사용이어야 한다 ---
        if wasUsed || deep
          GridCell cell_ = GetContainingGridCell(marker.x, marker.y, ws)
          if cell_ && cell_.markers.HasForm(marker)
            cell_.markers.RemoveAddedForm(marker)
            changes += 1
            Debug.Trace("AutoWalk: RefreshUserMapMarkerUsedListForWorld: removed marker " + GardenOfEden.IntToHex(marker.GetFormId()) + " from grid database", 1)
          endif
        endif
        if wasUsed
          usedList.RemoveAddedForm(marker)
          changes += 1
          Debug.Trace("AutoWalk: RefreshUserMapMarkerUsedListForWorld: removed marker " + GardenOfEden.IntToHex(marker.GetFormId()) + " from used list", 1)
        endif
        if !marker.IsDisabled()
          marker.Disable()
        endif
      endif
    endif
    i += 1
  endwhile
  Debug.Trace("AutoWalk: RefreshUserMapMarkerUsedListForWorld(" + WorldSpaceToString(ws) + "): done. changes=" + changes + ", usedList size=" + usedList.GetSize(), 1)
EndFunction

; Refreshes the user map marker list in the MCM.
Function RefreshUserMapMarkersForMCM()
  Debug.Trace("AutoWalk: RefreshUserMapMarkersForMCM() called...", 1)

  ; 지원하지 않는 월드스페이스(예: Diamond City/실내)에서는 usedList가 없어 슬롯을 복원할 수 없다.
  ; 예전에는 이때 슬롯을 모두 비웠는데, 슬롯(markerSlot0~29)은 세이브에 저장되는 프로퍼티라
  ; Diamond City에서 MCM을 열면 목록이 빈 채로 남는 문제가 있었다. 이 경우 슬롯을 건드리지 않는다.
  FormList[] lists = GetUserMapMarkerLists(GetPlayerWorldSpace())
  FormList usedList = lists[1]
  if !usedList
    Debug.Trace("AutoWalk: RefreshUserMapMarkersForMCM(): no usedList for world=" + GetPlayerWorldSpace() + ", keeping current slots.", 1)
    return
  endif

  int idx = 0
  while idx < GetMcmUserMapMarkerSlotCount()
    SetMcmUserMapMarkerSlot(idx, "")
    idx += 1
  endwhile

  Debug.Trace("AutoWalk: RefreshUserMapMarkersForMCM(): world=" + GetPlayerWorldSpace() + " usedList=" + usedList + ", size=" + usedList.GetSize(), 1)
  UserMarkerJsonEntry[] entries = LoadUserMapMarkerEntries(GetPlayerWorldSpace())
  bool entriesUsable = AreUserMarkerEntriesUsable(entries)
  idx = 0
  while idx < Math.Min(usedList.GetSize(), GetMcmUserMapMarkerSlotCount())
    ObjectReference marker = usedList.GetAt(idx) as ObjectReference
    string name = ""
    UserMapMarker umk
    if entriesUsable
      umk = FindUserMapMarker(entries, MarkerFormIdHexStr(marker.GetFormId()))
    else
      umk = LoadUserMapMarkerInfoLegacy(marker)
    endif
    if umk
      name = umk.name
    endif
    if !name || name == ""
      name = SUP_F4SE.MapMarkerGetName(marker)
    endif
    Debug.Trace("AutoWalk: RefreshUserMapMarkersForMCM(): markerName=" + name, 1)
    SetMcmUserMapMarkerSlot(idx, name)
    idx += 1
  endwhile

  MCM.RefreshMenu()
EndFunction

; Called when the MCM menu is opened.
Function OnMCMOpen()
  bDisplayUserMarkers = gDisplayUserMarkers
  RefreshUserMapMarkerUsedList()
  RefreshUserMapMarkersForMCM()
EndFunction

Function OnMCMClose()
  ; I don't know why the user map marker name does not update on Pip-boy map after editing the marker slot in MCM, but it works after user load same save 2 or more times after game start.
  ; But calling RefreshUserMapMarkerUsedList() here does not work.
EndFunction

; Updates the user map marker when user edits a marker slot in the MCM. If markerName is empty, the marker will be removed; otherwise, it will be added/updated.
Function UpdateUserMapMarkerList(int idx, string markerName)
  FormList[] lists = GetUserMapMarkerLists(GetPlayerWorldSpace())
  FormList usedList = lists[1]
  if !usedList
    Debug.Trace("AutoWalk: UpdateUserMapMarkerList(): ERROR: cannot find used list. Unsupported worldspace?", 1)
    return
  endif

  if usedList.GetSize() == 0 || idx > usedList.GetSize() - 1
    Debug.Trace("AutoWalk: UpdateUserMapMarkerList(): index out of range: idx=" + idx + ", list size=" + usedList.GetSize(), 1)
    if markerName != ""
      Debug.Trace("AutoWalk: UpdateUserMapMarkerList(): adding new user map marker with name " + markerName, 1)
      AddUserMapMarker(markerName)
    endif
    RefreshUserMapMarkersForMCM()
    return
  endif

  ObjectReference marker = usedList.GetAt(idx) as ObjectReference
  if markerName == ""
    WorldSpace ws = Game.GetPlayer().GetWorldSpace()
    GridCell cell_ = GetContainingGridCell(marker.x, marker.y, ws)
    if cell_ && cell_.markers.HasForm(marker)
      cell_.markers.RemoveAddedForm(marker)
      Debug.Trace("AutoWalk: UpdateUserMapMarkerList(): user marker " + GardenOfEden.IntToHex(marker.GetFormId()) + " removed from database", 1)
      Debug.Notification("AutoWalk: User map marker \"" + SUP_F4SE.MapMarkerGetName(marker) + "\" [" + GardenOfEden.IntToHex(marker.GetFormId()) + "] removed.")
    else
      Debug.Trace("AutoWalk: UpdateUserMapMarkerList(): ERROR: user marker " + GardenOfEden.IntToHex(marker.GetFormId()) + " not found in database", 1)
    endif
    usedList.RemoveAddedForm(marker)
    marker.Disable()
    ClearUserMapMarkerName(marker)
    RemoveUserMapMarker(marker)
    RefreshUserMapMarkersForMCM()
  else
    SetMcmUserMapMarkerSlot(idx, markerName)
    SaveUserMapMarkerInfo(marker, markerName) ; Save separately because SUP_F4SE.MapMarkerSetName is not reliable
    ApplyUserMapMarkerName(marker, markerName)
    Debug.Trace("AutoWalk: UpdateUserMapMarkerList(): user marker " + GardenOfEden.IntToHex(marker.GetFormId()) + " name changed to " + SUP_F4SE.MapMarkerGetName(marker), 1)
  endif
EndFunction

function UserMarkerShowHide(bool show)
  Debug.Trace("AutoWalk: UserMarkerShowHide: show=" + show, 1)
  gDisplayUserMarkers = show
  bDisplayUserMarkers = show
  FormList[] lists = GetUserMapMarkerLists(GetPlayerWorldSpace())
  FormList usedList = lists[1]
  if usedList
    int i = 0
    while i < usedList.GetSize()
      ObjectReference marker = usedList.GetAt(i) as ObjectReference
      if show
        marker.Enable()
      else
        marker.Disable()
      endif
      i += 1
    endwhile
  endif
EndFunction
; ======================
; === UTIL FUNCTIONS ===
; ======================

; float function GetFreeFallTimeMeters(float heightUnits)
;     float heightMeters = heightUnits * 0.01905
;     float gravity = 9.81
;     return Math.Sqrt(2.0 * heightMeters / gravity)
; endFunction

; 지면 Z 측정 결과가 유효한지. (INVALID_Z와의 부동소수 동등 비교 대신 충분히 떨어진 경계로 판정)
bool Function IsValidZ(float z)
  return z > -500000.0
EndFunction

float function GetFreeFallTime(float heightUnits)
    float gravityUnits = 515.0
    return Math.Sqrt(2.0 * heightUnits / gravityUnits)
endFunction

; Returns the ground Z coordinate at the specified (x, y, z) position.
; 지면 측정 전략 (2026-10):
;   1) navmesh   - 항상 시도. MoveToNearestNavmeshLocation은 전역 navmesh를 검색하므로
;                  원격/미로드 셀도 가능하지만 navmesh hole에서는 실패한다.
;   2) gravity   - 목적지 셀이 attached일 때 1순위. probe를 떨어뜨려 착지 Z를 얻고,
;                  성공하면 신뢰할 수 있는 확정값이므로 ZProbed=true로 재측정을 멈춘다.
;   3) raycast   - attached인데 gravity가 실패했을 때만 fallback (RayCast는 개활지에서만 유용).
; gravity/raycast는 둘 다 목적지 셀이 로드돼 있을 때만 의미가 있다. 실내 셀에서는 probe의
; 부모 셀이 플레이어 셀과 동일해 이 둘을 시도할 이유가 없으므로 attached 판정에서
; PlayerRef.IsInInterior()로 제외한다.
; 어떤 방법으로도 지면 Z를 얻지 못하면 INVALID_Z를 반환한다(판정은 IsValidZ()).
; probeLift: navmesh 검색을 시작할 높이(z 기준 위쪽). 실외는 지형에 묻히지 않도록 넉넉히(1000),
;            실내는 다른 층에 붙지 않도록 낮게 준다.
Float Function GetGroundZ(float x, float y, float z, float probeLift = 1000.0)
  bGroundProbeInProgress = true
  lastGroundProbeMode = GROUND_PROBE_NONE
  lastGroundProbeAttached = false
  ; 측정이 수 초 걸리므로, 측정 시작 시점의 목적지 정보에만 확정(ZProbed) 표시를 한다.
  ; (도중에 목적지가 바뀌면 새 목적지를 잘못 확정 처리하지 않도록)
  CustomDestinationMarkerInfo probeInfo = currentDestinationMarkerInfo
  Debug.Trace("AutoWalk: GetGroundZ: ground probe = " + GroundProbeForm, 1)
  ObjectReference probeObject = PlayerRef.PlaceAtMe(GroundProbeForm)
  probeObject.SetPosition(x, y, z + probeLift)
  ; PreloadExteriorCell()은 부르지 않는다. 예전에는 프로브를 옮긴 뒤 불렀는데, 그렇게 한 세션에서는 다음에
  ; 다른 월드스페이스(Diamond City)를 불러올 때 매번 크래시가 났다(Fallout4.exe+0375895, 2026-12-13에 단계별로 꺼 가며 확인.
  ; 프로브 생성/navmesh 스냅/낙하/RayCast/삭제는 그대로 두고 이 호출만 빼면 나지 않는다).
  ; 대신 목적지가 멀 때는 출발 시점의 navmesh 스냅이 실패하고("No Navmesh found"), 목적지 셀이 로드 그리드에
  ; 들어온 뒤 ReRequestGroundZ()의 재측정에서 값이 잡힌다(11:39:16 로그: 로드 직후 navmesh, 가까워지면 중력 낙하).
  probeObject.WaitFor3DLoad()

  ; --- 1) navmesh snap (remote-capable) ---

  float beforeX = probeObject.x
  float beforeY = probeObject.y
  float beforeZ = probeObject.z

  probeObject.MoveToNearestNavmeshLocation()

  float afterX = probeObject.x
  float afterY = probeObject.y
  float afterZ = probeObject.z
  float dX = afterX - beforeX
  float dY = afterY - beforeY
  float dZ = afterZ - beforeZ
  float moved = Math.Sqrt(dX * dX + dY * dY + dZ * dZ)
  lastGroundProbeNavmeshDriftXY = Math.Sqrt(dX * dX + dY * dY)

  Debug.Trace("AutoWalk: GetGroundZ: probe before=(" + beforeX as Int + "," + beforeY as Int + "," + beforeZ as Int + ") after=(" + afterX as Int + "," + afterY as Int + "," + afterZ as Int + ") moved=" + moved, 1)

  Debug.Trace("AutoWalk: GetGroundZ: navmesh ground Z=" + afterZ, 1)
  Debug.Notification("AutoWalk: DEBUG: Ground height by navmesh: Z = " + afterZ)
  ; MoveToNearestNavmeshLocation 은 리턴값이 없어 성공여부를 moved로 판단하고 실패인 경우 afterZ를 INVALID_Z로 설정
  if moved < 1.0
    Debug.Trace("AutoWalk: GetGroundZ: navmesh snap failed (moved=" + moved + "), afterZ invalid", 1)
    afterZ = INVALID_Z
  endif

  float probeZ = afterZ
  if IsValidZ(afterZ)
    lastGroundProbeMode = GROUND_PROBE_NAVMESH
  endif

  ; 중력 낙하와 RayCast는 둘 다 목적지 셀이 attached(플레이어 주변 로드 그리드, 기본 ±2셀)일
  ; 때만 의미가 있다. 원격 셀에서는 Havok이 돌지 않고(프로브가 떨어지지 않음) RayCast도
  ; 맞지 않으므로, 이 경우 navmesh 결과만 쓰고 RayCast 9발을 낭비하지 않는다.
  Cell probeCell = probeObject.GetParentCell()
  bool attached = !PlayerRef.IsInInterior() && probeCell != None && probeCell.IsAttached() && probeObject.Is3DLoaded()
  lastGroundProbeAttached = attached
  if !attached
    Debug.Trace("AutoWalk: GetGroundZ: target cell not attached (remote). navmesh only, skipping gravity/raycast.", 1)
  else
    ; --- 2) Gravity drop (primary) ---
    ; 개활지가 아닌 곳(나무/건물)에서는 RayCast가 캐노피 등에 맞아 부정확하므로 중력 낙하를 우선한다.
    ; 떨어뜨릴 시작 높이: 추정 Z / navmesh Z / 플레이어 Z 중 가장 높은 값 + 1000
    float startZ = Math.Max(Math.Max(z, afterZ), PlayerRef.Z) + 1000.0
    float floorZ = -100000.0
    if IsValidZ(afterZ)
      floorZ = afterZ - 3000.0 ; 이보다 더 떨어지면 지형을 뚫고 빠진 것으로 본다
    endif
    float dropZ = DropProbeGroundZ(probeObject, x, y, startZ, floorZ)
    if IsValidZ(dropZ)
      Debug.Notification("AutoWalk: DEBUG: Ground height by gravity: Z = " + dropZ)
      if IsValidZ(probeZ)
        probeZ = Math.Min(probeZ, dropZ)
      else
        probeZ = dropZ
      endif
      lastGroundProbeMode = GROUND_PROBE_GRAVITY
      ; 중력 낙하는 신뢰할 수 있는 확정값이므로 이후 재측정을 멈춘다.
      if probeInfo
        probeInfo.playerMarkerZProbed = true
        Debug.Trace("AutoWalk: GetGroundZ: ZProbed set to true (gravity).", 1)
      endif
    else
      ; --- 3) RayCast down (fallback: 중력 낙하가 실패했을 때만) ---
      float rayZ = RayCastGroundZ(x, y)
      Debug.Trace("AutoWalk: GetGroundZ: raycast ground Z=" + rayZ, 1)
      if IsValidZ(rayZ)
        Debug.Notification("AutoWalk: DEBUG: Ground height by raycast: Z = " + rayZ)
        ; navmesh와 raycast가 거의 일치(100 units = 1.905m)하면 정상으로 보고 확정
        if IsValidZ(afterZ) && Math.Abs(afterZ - rayZ) < 100.0 && probeInfo
          probeInfo.playerMarkerZProbed = true
          Debug.Trace("AutoWalk: GetGroundZ: ZProbed set to true (navmesh~raycast).", 1)
        endif
        if IsValidZ(probeZ)
          probeZ = Math.Min(probeZ, rayZ)
        else
          probeZ = rayZ
        endif
        lastGroundProbeMode = GROUND_PROBE_RAYCAST
      endif
    endif
  endif

  probeObject.Delete()
  bGroundProbeInProgress = false

  return probeZ
EndFunction

; 중력 낙하로 지면 Z를 측정한다. probe를 (x, y, startZ)에 놓고 정지할 때까지 0.1초 간격으로 폴링한다.
; (고정 Wait 대신 폴링이라 착지 즉시 반환되고, 높은 곳에서 떨어져도 잘리지 않는다.)
; Havok은 attached 셀에서만 시뮬레이션되므로, 1초 안에 전혀 낙하하지 않으면 INVALID_Z를 반환한다.
; floorZ 아래로 떨어지면(지형 관통) 또는 12초 안에 정지하지 않으면 INVALID_Z를 반환한다.
Float Function DropProbeGroundZ(ObjectReference probe, float x, float y, float startZ, float floorZ)
  probe.SetPosition(x, y, startZ)
  probe.ApplyHavokImpulse(0.0, 0.0, -1.0, 1.0) ; 잠든 Havok 바디를 깨운다
  float lastZ = probe.z
  bool started = false
  int stableCount = 0
  int i = 0
  while i < 120
    Utility.Wait(0.1)
    i += 1
    float curZ = probe.z
    if curZ < floorZ
      Debug.Trace("AutoWalk: DropProbeGroundZ: fell below floor (" + curZ + " < " + floorZ + "), giving up.", 1)
      return INVALID_Z
    endif
    if Math.Abs(lastZ - curZ) >= 2.0
      started = true
      stableCount = 0
    elseif started
      stableCount += 1
      if stableCount >= 6; 6=뭔가에 부딪혀 튄 다음 굴러 떨어질 시간을 충분히 줘본다
        Debug.Trace("AutoWalk: DropProbeGroundZ: landed Z=" + curZ + " (start=" + startZ + ", " + (i * 0.1) + "s)", 1)
        return curZ
      endif
    elseif i >= 10
      Debug.Trace("AutoWalk: DropProbeGroundZ: probe did not fall in 1s (havok inactive?), giving up.", 1)
      return INVALID_Z
    endif
    lastZ = curZ
  endWhile
  Debug.Trace("AutoWalk: DropProbeGroundZ: timed out without settling (Z=" + lastZ + ").", 1)
  return INVALID_Z
EndFunction

; (x, y)가 플레이어 셀 기준 로드 그리드(uGridsToLoad=5 → ±2셀, 셀 크기 4096) 안에 있는지.
; 프로브를 만들지 않고 목적지 셀의 attached 여부를 미리 판단하기 위한 가벼운 검사.
bool Function IsWithinLoadedGrid(float x, float y)
  if PlayerRef.IsInInterior()
    return false
  endif
  int pcx = Math.Floor(PlayerRef.X / 4096.0)
  int pcy = Math.Floor(PlayerRef.Y / 4096.0)
  int dcx = Math.Floor(x / 4096.0)
  int dcy = Math.Floor(y / 4096.0)
  return Math.Abs(dcx - pcx) <= 2.0 && Math.Abs(dcy - pcy) <= 2.0
EndFunction

; Casts a single ray straight down from high above the target and returns the terrain surface Z.
; Returns INVALID_Z if the raycast is invalid or misses (e.g. the target cell is not loaded).
Float Function RayCastGroundZSingle(float x, float y)
  GardenOfEden3:RayCastParams rp = new GardenOfEden3:RayCastParams
  rp.fRayStartPosX = x
  rp.fRayStartPosY = y
  rp.fRayStartPosZ = 30000.0 ; very high, safely above any terrain/structure
  rp.fRayLength = 60000.0
  rp.bCastDownward = true
  GardenOfEden3:RayCastResult rr = GardenOfEden3.RayCast(rp)
  if rr != None && rr.bValid && rr.bHasHit
    Debug.Trace("AutoWalk: RayCastGroundZSingle: hit Z=" + rr.fHitPosZ + " (node=" + rr.sHitNode + ", dist=" + rr.fHitDistance + ")", 1)
    return rr.fHitPosZ
  endif
  Debug.Trace("AutoWalk: RayCastGroundZSingle: no hit (valid=" + (rr != None && rr.bValid) + ").", 1)
  return INVALID_Z
EndFunction

; Casts several rays around (x, y) and returns the lowest ground Z.
; Trees/structures typically hang above the terrain, so the lowest hit among
; the center + surrounding rays is most likely the actual ground surface.
Float Function RayCastGroundZ(float x, float y)
  float[] zs = new Float[9]
  int count = 0
  float centerZ = RayCastGroundZSingle(x, y)
  if IsValidZ(centerZ)
    zs[count] = centerZ
    count += 1
  endif
  float radius = 300.0; 300 units = 5.715m, enough to get around tree canopies and other structures
  int ang = 0
  while ang < 360
    float rad = ang * 3.14159265 / 180.0
    float px = x + radius * Math.Cos(rad)
    float py = y + radius * Math.Sin(rad)
    float hz = RayCastGroundZSingle(px, py)
    if IsValidZ(hz)
      zs[count] = hz
      count += 1
    endif
    ang += 45
  endWhile
  if count == 0
    Debug.Trace("AutoWalk: RayCastGroundZ: all rays missed, returning -1.", 1)
    return INVALID_Z
  endif
  float min = zs[0]
  int i = 1
  while i < count
    if zs[i] < min
      min = zs[i]
    endif
    i += 1
  endWhile
  Debug.Trace("AutoWalk: RayCastGroundZ: hits=" + count + ", min Z=" + min, 1)
  return min
EndFunction

; Called while walking when the destination cell enters the loaded range.
; Re-probes the destination ground Z (navmesh may have failed at start for a remote
; navmesh hole; once the cell is loaded, RayCast can determine the exact terrain Z).
; Updates currentDestinationMarkerInfo and notifies AutoWalk to move the marker.
;
; 호출 빈도가 높으므로(도착 타이머 1~3초 + OnCellChange) 아래 조건이면 아무 일도 하지 않고 즉시 리턴한다:
;   - 이미 확정(ZProbed: gravity 착지 / navmesh~raycast 일치 / marker fix)
;   - 측정이 이미 진행 중
;   - 목적지 셀이 아직 로드 그리드 밖 (gravity/raycast 모두 불가, navmesh는 출발 시 이미 측정함)
;   - 목적지별 재측정 횟수(GROUND_REPROBE_MAX) 초과
; 실제 측정은 CallFunctionNoWait으로 비동기 실행해 AutoWalk의 OnTimer를 막지 않는다.
Function ReRequestGroundZ()
  CustomDestinationMarkerInfo info = currentDestinationMarkerInfo
  if !info || info.playerMarkerZProbed || bGroundProbeInProgress
    return
  endif
  if !IsDestinationInfoInPlayerSpace(info)
    ; 로컬 마커 정보인데 플레이어가 그 공간을 벗어났다. 다른 공간에서 같은 좌표를 재면 안 된다.
    return
  endif
  if !IsWithinLoadedGrid(info.playerMarkerX, info.playerMarkerY)
    return
  endif
  if info != groundReprobeInfo
    groundReprobeInfo = info
    groundReprobeCount = 0
  endif
  if groundReprobeCount >= GROUND_REPROBE_MAX
    return
  endif
  groundReprobeCount += 1
  bGroundProbeInProgress = true
  Debug.Trace("AutoWalk: ReRequestGroundZ: destination cell within loaded grid, re-probing (" + groundReprobeCount + "/" + GROUND_REPROBE_MAX + ")", 1)
  CallFunctionNoWait("ReRequestGroundZAsync", None)
EndFunction

Function ReRequestGroundZAsync()
  CustomDestinationMarkerInfo info = currentDestinationMarkerInfo
  if !info
    bGroundProbeInProgress = false
    return
  endif
  float curZ = info.playerMarkerZ
  float newZ = GetGroundZ(info.playerMarkerX, info.playerMarkerY, curZ)
  ; 목적지 셀이 아직 attached가 아니었다면(셀 전환 직후 로딩 딜레이 등) 중력 낙하/RayCast를
  ; 시도조차 못 한 것이므로 실패가 아니다. 재측정 횟수를 돌려줘 다음 타이머에서 다시 시도하게 한다.
  ; (상한 GROUND_REPROBE_MAX는 attached 상태에서 실제로 측정했는데 실패한 경우에만 소모된다.)
  if !lastGroundProbeAttached && info == groundReprobeInfo && groundReprobeCount > 0
    groundReprobeCount -= 1
    Debug.Trace("AutoWalk: ReRequestGroundZAsync: target cell not attached yet, attempt not counted (" + groundReprobeCount + "/" + GROUND_REPROBE_MAX + ")", 1)
  endif
  if info != currentDestinationMarkerInfo
    ; 측정 중에 목적지가 바뀌었다(새 마커). 이 결과는 버린다.
    Debug.Trace("AutoWalk: ReRequestGroundZAsync: destination changed during probe, discarding.", 1)
  elseif !IsValidZ(newZ)
    Debug.Trace("AutoWalk: ReRequestGroundZAsync: no ground Z obtained, keeping Z=" + curZ, 1)
  else
    float delta = newZ - curZ
    ; RayCast 결과만 해당: 나무 캐노피 등은 지면보다 항상 높으므로 크게 위로 점프하는 값
    ; (예: 1485 → 17781)은 오측정으로 무시한다. 중력 낙하 결과는 신뢰한다.
    if delta > 3000.0 && lastGroundProbeMode == GROUND_PROBE_RAYCAST
      Debug.Trace("AutoWalk: ReRequestGroundZAsync: ignoring implausible raycast upward jump " + curZ + " -> " + newZ, 1)
    elseif Math.Abs(delta) < 16.0
      ; 사실상 변화 없음 → 이벤트(마커 SetPosition / SetPlayerMapMarker)를 보내지 않는다.
      Debug.Trace("AutoWalk: ReRequestGroundZAsync: Z unchanged (" + curZ + " -> " + newZ + "), mode=" + lastGroundProbeMode, 1)
    else
      Debug.Trace("AutoWalk: ReRequestGroundZAsync: updated Z " + curZ + " -> " + newZ + ", mode=" + lastGroundProbeMode + ", probed=" + info.playerMarkerZProbed, 1)
      info.playerMarkerZ = newZ
      SendUpdateCustomDestination(false, true)
    endif
  endif
  bGroundProbeInProgress = false
EndFunction

; Sets the player map marker at the specified worldspace and position.
Function SetPlayerMapMarker(WorldSpace targetWorldSpace, float posX, float posY, float posZ)
  SUP_F4SE.RegisterForSUPEvent("OnPlayerMapMarkerStateChange", self as Form, "Mors:AutoWalkMarkerDB", "OnPlayerMapMarkerStateChange", false, false)
  SUP_F4SE.SetPlayerMapMarker(targetWorldSpace, posX, posY, posZ)
  SUP_F4SE.RegisterForSUPEvent("OnPlayerMapMarkerStateChange", self as Form, "Mors:AutoWalkMarkerDB", "OnPlayerMapMarkerStateChange", true, false)
EndFunction

; Returns the last 6 hex digits of a form ID as a string.
String Function MarkerFormIdHexStr(int formID, bool isEslPlugin = false)
  String formIDString = GardenOfEden.IntToHex(formID)
  int len = StringUtil.GetLength(formIDString)
  int extractDigits = 6
  if isEslPlugin
    extractDigits = 3 ; ESL plugin form IDs have only 3 hex digits
  endif
  int start = len - extractDigits
  if start >= 0
    return StringUtil.Substring(formIDString, start, extractDigits)
  else
    return formIDString
  endif
EndFunction

; Returns the current state of the marker database.
int Function GetDBState()
  return databaseState
EndFunction

; Pip-Boy 커스텀 마커가 찍힌 월드스페이스. 마커가 없거나 월드스페이스를 알 수 없으면 플레이어의 월드스페이스.
; (OnPlayerMapMarkerStateChange 이벤트가 넘겨주는 월드스페이스는 항상 None이라 쓸 수 없고,
;  SUP_F4SE.GetPlayerMapMarkerInfo().MarkerWorldSpace는 제대로 나온다.)
WorldSpace Function GetCustomMarkerWorldSpace()
  SUP_F4SE:SUPReferenceInfo info = SUP_F4SE.GetPlayerMapMarkerInfo()
  if info && info.exists && info.MarkerWorldSpace != None
    return info.MarkerWorldSpace
  endif
  return GetPlayerWorldSpace()
EndFunction

; Gets and caches the player's current worldspace.
WorldSpace Function GetPlayerWorldSpace()
  ; TODO: Should Diamond City and Goodneighbor be treated as Commonwealth?
  WorldSpace ws = Game.GetPlayer().GetWorldSpace()
  if ws != None
    lastPlayerWorldSpace = ws
  else
    Debug.Trace("AutoWalk: GetPlayerWorldSpace: Player worldspace is None. Location = " + Game.GetPlayer().GetCurrentLocation(), 1)
  endif
  return lastPlayerWorldSpace
EndFunction

; Converts a WorldSpace object to a readable string name.
String Function WorldSpaceToString(WorldSpace ws)
  if ws == None
    return "None"
  endif
  if ws == WorldSpaceCommonwealth
    return "Commonwealth"
  elseif ws == WorldSpaceDiamondCity
    return "DiamondCity"
  elseif ws == WorldSpaceGoodNeighbor
    return "GoodNeighbor"
  elseif ws == WorldSpaceSanctuaryHills
    return "SanctuaryHills"
  elseif ws == WorldSpaceFarHarbor
    return "FarHarbor"
  elseif ws == WorldSpaceNukaWorld
    return "NukaWorld"
  else
    return ws as String
  endif
EndFunction

; =====================================
; ========= MOD MANAGEMENT ============
; =====================================

Quest property AutoWalkQuest auto
Quest property AWR_DstMenuQuest auto
Quest property AWR_ThreatDetectorQuest auto

Function PrepareUninstall()
; Stop any timers, events, or other ongoing processes here to ensure a clean uninstall.
  if AutoWalkQuest.IsRunning()
    Debug.Trace("AutoWalk: Stopping AutoWalkQuest...", 1)
  AutoWalkQuest.Stop()
  endif
  if AWR_DstMenuQuest.IsRunning()
    Debug.Trace("AutoWalk: Stopping AWR_DstMenuQuest...", 1)
    AWR_DstMenuQuest.Stop()
  endif
  if AWR_ThreatDetectorQuest.IsRunning()
    Debug.Trace("AutoWalk: Stopping AWR_ThreatDetectorQuest...", 1)
    AWR_ThreatDetectorQuest.Stop()
  endif
  if localDstMarkerRef
    Debug.Trace("AutoWalk: Deleting local destination marker " + localDstMarkerRef, 1)
    localDstMarkerRef.Delete()
    localDstMarkerRef = None
  endif
EndFunction

Function UnsetGhostFlag()
  PlayerRef.SetGhost(false)
EndFunction
