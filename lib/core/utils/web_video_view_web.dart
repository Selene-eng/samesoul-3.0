import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

@JS('document.createElement')
external JSObject _createElement(JSString tagName);

@JS('window.open')
external JSAny? _windowOpen(JSString url, JSString target);

extension type _CssStyle._(JSObject _) implements JSObject {
  external set width(String value);
  external set height(String value);
  external set objectFit(String value);
  external set backgroundColor(String value);
  external set borderRadius(String value);
  external set border(String value);
  external set outline(String value);
}

extension type _HtmlVideoElement._(JSObject _) implements JSObject {
  external set src(String value);
  external set poster(String value);
  external set controls(bool value);
  external set autoplay(bool value);
  external set loop(bool value);
  external set muted(bool value);
  external set playsInline(bool value);
  external set preload(String value);
  external _CssStyle get style;
}

final Set<String> _registeredVideoViews = <String>{};

Widget buildPlatformVideoPlayer({
  required String videoUrl,
  String? posterUrl,
  bool autoPlay = false,
  bool showControls = true,
  double borderRadius = 18,
}) {
  final viewType = 'samesoul-video-${videoUrl.hashCode}-${autoPlay ? "auto" : "man"}-${borderRadius.round()}';
  if (_registeredVideoViews.add(viewType)) {
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int _) {
      final el = _createElement('video'.toJS) as _HtmlVideoElement;
      el.src = videoUrl;
      if (posterUrl != null && posterUrl.isNotEmpty) {
        el.poster = posterUrl;
      }
      el.controls = showControls;
      el.autoplay = autoPlay;
      el.loop = true;
      el.muted = false;
      el.playsInline = true;
      el.preload = 'metadata';
      el.style
        ..width = '100%'
        ..height = '100%'
        ..objectFit = 'cover'
        ..backgroundColor = '#0E1117'
        ..borderRadius = '${borderRadius.round()}px'
        ..border = 'none'
        ..outline = 'none';
      return el;
    });
  }
  return HtmlElementView(viewType: viewType);
}

void openExternalMediaUrl(String url) {
  if (url.trim().isEmpty) return;
  _windowOpen(url.toJS, '_blank'.toJS);
}
