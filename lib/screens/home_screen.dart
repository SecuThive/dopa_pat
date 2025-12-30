import 'dart:async';
import 'dart:ui' as ui;
import 'dart:io';
import 'dart:convert'; // JSON 변환용
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; 
import 'package:flutter/rendering.dart'; 
import 'package:image_picker/image_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart'; // 저장소
import '../widgets/sprite_widget.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin, WidgetsBindingObserver {
  int _coin = 8000; 
  bool _isEditMode = false; 
  bool _isCapturing = false; // 캡처 중인지 확인

  static const platform = MethodChannel('com.dopa_pet/wallpaper');
  final GlobalKey _repaintKey = GlobalKey(); 
  final String _sheetPath = 'assets/images/Furnitures.png'; 
  final ImagePicker _picker = ImagePicker();
  
  // --- 데이터 변수들 ---
  int _selectedRoomIndex = 0; 
  int _selectedWallIndex = 0;
  File? _customWallFile; 
  List<String> _purchasedRoomIds = ['bg_basic']; 
  List<String> _purchasedWallIds = ['wall_none'];
  List<String> _purchasedItemIds = []; 
  List<String> _placedItemIds = [];    

  // 제스처 변수
  double _startTop = 0;
  double _startLeft = 0;
  double _startRight = 0;
  double _startScale = 1.0;
  double _startRotation = 0.0;

  late AnimationController _bgMoveController;

  // 기본 데이터 (초기값)
  final List<Map<String, dynamic>> _roomBackgrounds = [
    {'id': 'bg_basic', 'name': '기본 코지', 'path': 'assets/images/bg_room.png', 'price': 0},
    {'id': 'bg_blue', 'name': '시원한 블루', 'path': 'assets/images/bg_blue.png', 'price': 500},
    {'id': 'bg_wizard', 'name': '마법사의 방', 'path': 'assets/images/bg_wizard.png', 'price': 1000},
    {'id': 'bg_future', 'name': '미래 도시', 'path': 'assets/images/bg_future.png', 'price': 1500},
  ];

  final List<Map<String, dynamic>> _wallpapers = [
    {'id': 'wall_none', 'name': '고정 배경', 'path': '', 'color': const Color(0xFFEBC8A6), 'price': 0, 'move': false}, 
    {'id': 'wall_sky', 'name': '흐르는 하늘', 'path': 'assets/images/wall_sky.jpg', 'color': const Color(0xFF87CEEB), 'price': 500, 'move': true}, 
    {'id': 'wall_space', 'name': '움직이는 우주', 'path': 'assets/images/wall_space.jpg', 'color': const Color(0xFF1A1A2E), 'price': 800, 'move': true},
    {'id': 'wall_grid', 'name': '패턴 무빙', 'path': 'assets/images/wall_grid.jpg', 'color': const Color(0xFFF0F0F0), 'price': 300, 'move': true},
  ];

  // 가구 목록 (위치 정보 포함)
  List<Map<String, dynamic>> _roomItems = [
    {'id': 'cat_tower', 'name': '캣타워', 'price': 500, 'type': 1, 'top': 180.0, 'left': 40.0, 'sx': 287.0, 'sy': 15.0, 'sw': 64.0, 'sh': 110.0, 'scale': 0.6, 'angle': 0.0},
    {'id': 'blue_bed', 'name': '파란 침대', 'price': 300, 'type': 1, 'top': 260.0, 'left': 160.0, 'sx': 202.0, 'sy': 137.0, 'sw': 110.0, 'sh': 82.0, 'scale': 0.6, 'angle': 0.0},
    {'id': 'wood_shelf', 'name': '원목 선반', 'price': 400, 'type': 1, 'top': 190.0, 'right': 30.0, 'sx': 14.0, 'sy': 288.0, 'sw': 100.0, 'sh': 128.0, 'scale': 0.6, 'angle': 0.0},
    {'id': 'plant', 'name': '화분', 'price': 150, 'type': 1, 'top': 320.0, 'left': 180.0, 'sx': 140.0, 'sy': 298.0, 'sw': 45.0, 'sh': 108.0, 'scale': 0.5, 'angle': 0.0},
    {'id': 'food_bowl', 'name': '밥그릇', 'price': 50, 'type': 0, 'top': 270.0, 'left': 100.0, 'sx': 266.0, 'sy': 463.0, 'sw': 43.0, 'sh': 37.0, 'scale': 0.8, 'angle': 0.0},
  ];

  @override
  void initState() {
    super.initState();
    // 움직임 애니메이션
    _bgMoveController = AnimationController(vsync: this, duration: const Duration(seconds: 20))..repeat(reverse: true);
    // ★ 저장된 데이터 불러오기
    _loadData();
  }

  @override
  void dispose() {
    _bgMoveController.dispose();
    super.dispose();
  }

  // --- [데이터 저장/불러오기 로직] ---

  // 1. 데이터 불러오기
  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _coin = prefs.getInt('coin') ?? 8000;
      _selectedRoomIndex = prefs.getInt('selectedRoomIndex') ?? 0;
      _selectedWallIndex = prefs.getInt('selectedWallIndex') ?? 0;
      
      _purchasedRoomIds = prefs.getStringList('purchasedRoomIds') ?? ['bg_basic'];
      _purchasedWallIds = prefs.getStringList('purchasedWallIds') ?? ['wall_none'];
      _purchasedItemIds = prefs.getStringList('purchasedItemIds') ?? [];
      _placedItemIds = prefs.getStringList('placedItemIds') ?? [];

      // 가구 위치/크기 정보 불러오기 (JSON String -> List<Map>)
      String? savedItems = prefs.getString('roomItems');
      if (savedItems != null) {
        List<dynamic> decoded = jsonDecode(savedItems);
        _roomItems = decoded.map((e) => e as Map<String, dynamic>).toList();
      }

      // 사용자 배경 이미지 경로 불러오기
      String? customWallPath = prefs.getString('customWallPath');
      if (customWallPath != null && File(customWallPath).existsSync()) {
        _customWallFile = File(customWallPath);
        if (prefs.getBool('isCustomWallSelected') == true) {
          _selectedWallIndex = -1;
        }
      }
    });
  }

  // 2. 데이터 저장하기
  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setInt('coin', _coin);
    prefs.setInt('selectedRoomIndex', _selectedRoomIndex);
    prefs.setInt('selectedWallIndex', _selectedWallIndex);
    prefs.setStringList('purchasedRoomIds', _purchasedRoomIds);
    prefs.setStringList('purchasedWallIds', _purchasedWallIds);
    prefs.setStringList('purchasedItemIds', _purchasedItemIds);
    prefs.setStringList('placedItemIds', _placedItemIds);
    
    // 가구 정보는 JSON 문자열로 변환해서 저장
    String encodedItems = jsonEncode(_roomItems);
    prefs.setString('roomItems', encodedItems);

    if (_customWallFile != null) {
      prefs.setString('customWallPath', _customWallFile!.path);
      prefs.setBool('isCustomWallSelected', _selectedWallIndex == -1);
    }
  }

  void _toggleEditMode() {
    setState(() {
      _isEditMode = !_isEditMode;
    });
  }

  Future<void> _pickCustomWallpaper() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      setState(() {
        _customWallFile = File(image.path);
        _selectedWallIndex = -1; 
      });
      _saveData(); // 저장
    }
  }

  // ★ 네이티브 통신: 배경화면 설정
  Future<void> _setWallpaper(int locationType) async {
    setState(() {
      _isEditMode = false;
      _isCapturing = true; // 움직임 멈추고 정중앙 정렬
    });
    
    // UI 반영될 때까지 대기 (확실하게 멈춘 후 찍기 위함)
    await Future.delayed(const Duration(milliseconds: 300)); 

    try {
      final boundary = _repaintKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final ui.Image image = await boundary.toImage(pixelRatio: 3.0); 
      final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final Uint8List pngBytes = byteData!.buffer.asUint8List();

      final directory = await getApplicationDocumentsDirectory();
      final File imgFile = File('${directory.path}/my_room_wallpaper.png');
      await imgFile.writeAsBytes(pngBytes);

      final String result = await platform.invokeMethod('setWallpaper', {
        'path': imgFile.path,
        'location': locationType, 
      });
      
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("성공: $result 📱")));

    } catch (e) {
      print("배경 설정 오류: $e");
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("오류가 발생했습니다.")));
    } finally {
      // 작업 끝나면 다시 움직임 활성화
      setState(() {
        _isCapturing = false; 
      });
    }
  }

  void _showSetWallpaperDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2D3E),
        title: const Text("배경화면으로 설정", style: TextStyle(color: Colors.white)),
        content: const Text("설정할 위치를 선택해주세요.", style: TextStyle(color: Colors.white70)),
        actions: [
          // ★ "둘 다" 버튼 삭제하고, 하나씩 확실하게!
          TextButton(
            onPressed: () { Navigator.pop(context); _setWallpaper(1); },
            child: const Text("홈 화면", style: TextStyle(color: Color(0xFFE94560), fontSize: 16)),
          ),
          TextButton(
            onPressed: () { Navigator.pop(context); _setWallpaper(2); },
            child: const Text("잠금 화면", style: TextStyle(color: Color(0xFFE94560), fontSize: 16)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("취소", style: TextStyle(color: Colors.white54)),
          ),
        ],
      ),
    );
  }

  void _showShop() {
    if (_isEditMode) return;
    showModalBottomSheet(
      context: context, backgroundColor: Colors.transparent, isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(builder: (BuildContext context, StateSetter setModalState) {
          return BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10), child: Container(
            height: MediaQuery.of(context).size.height * 0.8, 
            decoration: BoxDecoration(color: Colors.black.withOpacity(0.85), borderRadius: const BorderRadius.vertical(top: Radius.circular(30)), border: Border.all(color: Colors.white12)),
            child: Column(children: [
              Container(margin: const EdgeInsets.only(top: 10, bottom: 20), width: 40, height: 5, decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(10))),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 25), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text("인테리어 샵 🏠", style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                Text("💰 $_coin", style: const TextStyle(color: Color(0xFFFFD700), fontSize: 18, fontWeight: FontWeight.bold)),
              ])),
              
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 30),
                  children: [
                    // 1. 방 테마
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 25), child: Text("🎨 방 테마", style: TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.bold))),
                    const SizedBox(height: 10),
                    SizedBox(height: 100, child: ListView.builder(padding: const EdgeInsets.symmetric(horizontal: 20), scrollDirection: Axis.horizontal, itemCount: _roomBackgrounds.length, itemBuilder: (context, index) { final bg = _roomBackgrounds[index]; bool isOwned = _purchasedRoomIds.contains(bg['id']); bool isEquipped = _selectedRoomIndex == index; return _buildShopItem(bg, isOwned, isEquipped, () { if (isOwned) { setState(() => _selectedRoomIndex = index); setModalState(() {}); _saveData(); } else if (_coin >= bg['price']) { setState(() { _coin -= bg['price'] as int; _purchasedRoomIds.add(bg['id']); _selectedRoomIndex = index; }); setModalState(() {}); _saveData(); } }); })),
                    const SizedBox(height: 25),

                    // 2. 전체 배경
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 25), child: Text("🖼️ 전체 배경", style: TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.bold))),
                    const SizedBox(height: 10),
                    SizedBox(height: 100, child: ListView(padding: const EdgeInsets.symmetric(horizontal: 20), scrollDirection: Axis.horizontal, children: [
                          GestureDetector(onTap: () async { await _pickCustomWallpaper(); setModalState(() {}); }, child: Container(width: 80, margin: const EdgeInsets.only(right: 15), decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: _selectedWallIndex == -1 ? const Color(0xFFE94560) : Colors.white24, width: _selectedWallIndex == -1 ? 3 : 1), color: Colors.white10), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: const [Icon(Icons.add_photo_alternate, color: Colors.white, size: 30), SizedBox(height: 5), Text("내 사진", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold))]))),
                          ...List.generate(_wallpapers.length, (index) { final wall = _wallpapers[index]; bool isOwned = _purchasedWallIds.contains(wall['id']); bool isEquipped = _selectedWallIndex == index; return _buildShopItem(wall, isOwned, isEquipped, () { if (isOwned) { setState(() => _selectedWallIndex = index); setModalState(() {}); _saveData(); } else if (_coin >= wall['price']) { setState(() { _coin -= wall['price'] as int; _purchasedWallIds.add(wall['id']); _selectedWallIndex = index; }); setModalState(() {}); _saveData(); } }); }),
                    ])),
                    const SizedBox(height: 25),

                    // 3. 가구
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 25), child: Text("🪑 가구", style: TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.bold))),
                    const SizedBox(height: 10),
                    GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), padding: const EdgeInsets.symmetric(horizontal: 20), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 0.8), itemCount: _roomItems.length, itemBuilder: (context, index) { final item = _roomItems[index]; bool isPurchased = _purchasedItemIds.contains(item['id']); bool isPlaced = _placedItemIds.contains(item['id']); return GestureDetector(onTap: () { if (isPurchased) { setState(() { if (isPlaced) _placedItemIds.remove(item['id']); else _placedItemIds.add(item['id']); }); setModalState(() {}); _saveData(); } else if (_coin >= item['price']) { setState(() { _coin -= item['price'] as int; _purchasedItemIds.add(item['id']); }); setModalState(() {}); _saveData(); } }, child: Container(decoration: BoxDecoration(color: isPlaced ? const Color(0xFFE94560).withOpacity(0.2) : Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(15), border: Border.all(color: isPlaced ? const Color(0xFFE94560) : Colors.white12, width: isPlaced ? 2 : 1)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Expanded(child: Center(child: SpriteWidget(imagePath: _sheetPath, x: item['sx'], y: item['sy'], width: item['sw'], height: item['sh'], scale: 0.5))), Text(item['name'], style: const TextStyle(color: Colors.white, fontSize: 12)), Text(isPlaced ? "배치됨" : (isPurchased ? "보유" : "${item['price']}"), style: TextStyle(color: isPlaced ? const Color(0xFFE94560) : Colors.white54, fontSize: 11, fontWeight: FontWeight.bold)), const SizedBox(height: 5)]))); }),
                  ],
                ),
              ),
            ]),
          ));
        });
      },
    );
  }

  Widget _buildShopItem(Map<String, dynamic> item, bool isOwned, bool isEquipped, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 80, margin: const EdgeInsets.only(right: 15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: isEquipped ? const Color(0xFFE94560) : Colors.white24, width: isEquipped ? 3 : 1),
          color: item.containsKey('color') ? item['color'] : Colors.black26,
          image: (item['path'] != null && item['path'].isNotEmpty) ? DecorationImage(image: AssetImage(item['path']), fit: BoxFit.cover, filterQuality: FilterQuality.none) : null,
        ),
        child: isOwned
            ? (isEquipped ? const Center(child: Icon(Icons.check_circle, color: Color(0xFFE94560), size: 30)) : null)
            : Container(alignment: Alignment.bottomCenter, decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14)), padding: const EdgeInsets.all(5), child: Text("${item['price']} C", style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold))),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    List<Map<String, dynamic>> placedItems = _roomItems.where((item) => _placedItemIds.contains(item['id'])).toList();
    if (!_isEditMode) placedItems.sort((a, b) => a['top'].compareTo(b['top']));

    Widget backgroundImage;
    if (_selectedWallIndex == -1 && _customWallFile != null) {
      backgroundImage = Image.file(_customWallFile!, fit: BoxFit.cover, filterQuality: FilterQuality.medium);
    } else {
      final currentWall = _wallpapers[_selectedWallIndex];
      backgroundImage = (currentWall['path'] != null && currentWall['path'].isNotEmpty)
          ? Image.asset(currentWall['path'], fit: BoxFit.cover, filterQuality: FilterQuality.none, errorBuilder: (context, error, stackTrace) => Container(color: currentWall['color']))
          : Container(color: currentWall['color']);
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // ★★★ 1. 캡처 영역 ★★★
          RepaintBoundary(
            key: _repaintKey,
            child: Stack(
              children: [
                // 1-1. 앱 배경
                AnimatedBuilder(
                  animation: _bgMoveController,
                  builder: (context, child) {
                    // ★ 캡처 중(_isCapturing)일 때는 확대 끄고 정중앙!
                    // 평소에는 1.1배 확대 + 좌우 무빙
                    double scale = _isCapturing ? 1.0 : 1.1;
                    Alignment align = _isCapturing 
                        ? Alignment.center 
                        : Alignment(_bgMoveController.value * 2 - 1, 0);

                    return Positioned.fill(
                      child: Transform.scale(
                        scale: scale, 
                        child: Align(
                          alignment: align,
                          child: SizedBox(
                            width: MediaQuery.of(context).size.width,
                            height: MediaQuery.of(context).size.height,
                            child: backgroundImage,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                Center(
                  child: AspectRatio(
                    aspectRatio: 1.0, 
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(child: Image.asset(_roomBackgrounds[_selectedRoomIndex]['path'], fit: BoxFit.contain, filterQuality: FilterQuality.none, errorBuilder: (context, error, stackTrace) => Container())),
                        ...placedItems.map((item) {
                          if (!item.containsKey('angle')) item['angle'] = 0.0;
                          return Positioned(
                            top: item['top'], left: item.containsKey('left') ? item['left'] : null, right: item.containsKey('right') ? item['right'] : null,
                            child: Listener(
                              onPointerDown: (event) { if (_isEditMode) setState(() { _placedItemIds.remove(item['id']); _placedItemIds.add(item['id']); }); },
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onScaleStart: (details) { if (!_isEditMode) return; _startTop = item['top']; _startLeft = item.containsKey('left') ? item['left'] : 0; _startRight = item.containsKey('right') ? item['right'] : 0; _startScale = item['scale']; _startRotation = item['angle']; },
                                onScaleUpdate: (details) { 
                                  if (!_isEditMode) return; 
                                  setState(() { 
                                    item['top'] += details.focalPointDelta.dy; 
                                    if (item.containsKey('left')) item['left'] += details.focalPointDelta.dx; 
                                    else if (item.containsKey('right')) item['right'] -= details.focalPointDelta.dx; 
                                    double newScale = _startScale * details.scale; 
                                    if (newScale > 0.3 && newScale < 2.0) item['scale'] = newScale; 
                                    item['angle'] = _startRotation + details.rotation; 
                                  }); 
                                },
                                // ★ 편집 끝날 때(손 뗄 때) 저장!
                                onScaleEnd: (details) => _saveData(),
                                child: Container(decoration: _isEditMode ? BoxDecoration(border: Border.all(color: Colors.white.withOpacity(0.5), width: 1, style: BorderStyle.solid)) : null, child: Transform.rotate(angle: item['angle'], child: SpriteWidget(imagePath: _sheetPath, x: item['sx'], y: item['sy'], width: item['sw'], height: item['sh'], scale: item['scale']))),
                              ),
                            ),
                          );
                        }).toList(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 2. UI 레이어
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("MY COZY ROOM", style: GoogleFonts.montserrat(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold, shadows: [Shadow(blurRadius: 5, color: Colors.black45)])),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: _toggleEditMode,
                            child: Container(margin: const EdgeInsets.only(right: 10), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: _isEditMode ? const Color(0xFFE94560) : Colors.black.withOpacity(0.7), borderRadius: BorderRadius.circular(20)), child: Row(children: [Icon(_isEditMode ? Icons.check : Icons.build, color: Colors.white, size: 16), const SizedBox(width: 5), Text(_isEditMode ? "완료" : "편집", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))])),
                          ),
                          GestureDetector(
                            onTap: _showShop,
                            child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: Colors.black.withOpacity(0.7), borderRadius: BorderRadius.circular(20)), child: Row(children: [const Text("🏠 ", style: TextStyle(fontSize: 16)), const Text("상점", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))])),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 30),
                  decoration: BoxDecoration(gradient: LinearGradient(colors: [Colors.transparent, Colors.black.withOpacity(0.8)], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
                  child: Column(
                    children: [
                      Text("나만의 방을 핸드폰 배경으로! ✨", style: const TextStyle(color: Colors.white, fontSize: 16, shadows: [Shadow(blurRadius: 4, color: Colors.black)])),
                      const SizedBox(height: 20),
                      GestureDetector(
                        onTap: _showSetWallpaperDialog,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE94560), 
                            borderRadius: BorderRadius.circular(30),
                            boxShadow: [BoxShadow(color: const Color(0xFFE94560).withOpacity(0.4), blurRadius: 15, spreadRadius: 2)]
                          ),
                          child: const Center(
                            child: Text("📱 배경화면 적용하기", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}