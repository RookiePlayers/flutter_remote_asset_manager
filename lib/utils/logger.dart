// ignore_for_file: avoid_developer.log

import 'dart:io';
import 'package:chalkdart/chalk.dart';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';

class Logger {
  static const String _tag = "INFO";

  static void log(String message) {
    final location = _getLocation();
    developer.log(
        "${DateTime.now().toIso8601String()} $_tag: $message ${chalk.grey('Location: $location')}");
  }

  static void error(Object? object) {
    final location = _getLocation();
    FlutterError.onError = (FlutterErrorDetails details) {
      //FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    };
    developer.log(
        "${DateTime.now().toIso8601String()} ${chalk.red("ERROR: $object")} ${chalk.grey('Location: $location')}");
  }

  static void test(Object? object) {
    final location = _getLocation();
    developer.log(
        "${DateTime.now().toIso8601String()} ${chalk.green("TEST: $object")} ${chalk.grey('Location: $location')}");
  }

  static void highlight(Object? object) {
    final location = _getLocation();
    developer.log(
        "${DateTime.now().toIso8601String()} ${chalk.yellowBright("HIGHLIGHT: $object")} ${chalk.grey('Location: $location')}");
  }

  static void warn(Object? object) {
    final location = _getLocation();
    FlutterError.onError = (FlutterErrorDetails details) {
     // FirebaseCrashlytics.instance.recordFlutterError(details);
    };
    developer.log(
        "${DateTime.now().toIso8601String()} ${chalk.yellow("Warning: $object")} ${chalk.grey('Location: $location')}");
  }

  static void info(Object? object) {
    final location = _getLocation();
    developer.log(
        "${DateTime.now().toIso8601String()} ${chalk.grey("INFO: $object")} ${chalk.grey('Location: $location')}");
  }

  static void task(Object? object) {
    final location = _getLocation();
    developer.log(
        "${DateTime.now().toIso8601String()} ${chalk.green("TASK: $object ✔")} ${chalk.grey('Location: $location')}");
  }

  static void custom(Object? object, String color) {
    final location = _getLocation();
    developer.log(
        "${DateTime.now().toIso8601String()} ${chalk.hex(color)("CUSTOM: $object")} ${chalk.grey('Location: $location')}");
  }

  static String _getLocation() {
    final trace = StackTrace.current.toString().split('\n')[2];
    final match = RegExp(r'\((.*):(\d+):\d+\)').firstMatch(trace);
    if (match != null) {
      final packagePath = match.group(1);
      final line = match.group(2);
      if (packagePath != null) {
        final path = packagePath.split('package:').last;
        final fragmented = RegExp(r'\w+\/').firstMatch(path);
        final result = path.replaceFirst(fragmented?.group(0) ?? '', 'lib/');
        final absolutePath =
            Uri.file(Directory.current.path).resolve(result).toFilePath();
        return '.$absolutePath:$line';
      }
    }
    return 'unknown';
  }
}
