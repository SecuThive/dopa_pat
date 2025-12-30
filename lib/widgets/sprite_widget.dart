import 'package:flutter/material.dart';

class SpriteWidget extends StatelessWidget {
  final String imagePath;
  final double x;      // 자를 시작점 X
  final double y;      // 자를 시작점 Y
  final double width;  // 자를 폭
  final double height; // 자를 높이
  final double scale;  // 화면 배율

  const SpriteWidget({
    super.key,
    required this.imagePath,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.scale = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width * scale,
      height: height * scale,
      // 디버깅용: 영역 확인하려면 아래 주석 해제
      // decoration: BoxDecoration(border: Border.all(color: Colors.red, width: 1)),
      child: ClipRect(
        child: SizedBox(
          width: width * scale,
          height: height * scale,
          child: OverflowBox(
            maxWidth: double.infinity,
            maxHeight: double.infinity,
            alignment: Alignment.topLeft,
            child: Transform.scale(
              scale: scale, // 1. 확대/축소 먼저 하고
              alignment: Alignment.topLeft,
              child: Transform.translate(
                offset: Offset(-x, -y), // 2. 좌표만큼 이동시켜서 보여줌
                child: Image.asset(
                  imagePath,
                  fit: BoxFit.none,
                  alignment: Alignment.topLeft,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}