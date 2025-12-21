import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class CheckInLog {
  final String contractId;
  final double electricityIndex; 
  final double waterIndex;       
  final List<String> photoUrls;  
  final DateTime timestamp;

  CheckInLog({
    required this.contractId,
    required this.electricityIndex,
    required this.waterIndex,
    required this.photoUrls,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() => {
    'contractId': contractId,
    'electricityIndex': electricityIndex,
    'waterIndex': waterIndex,
    'photoUrls': photoUrls,
    'timestamp': timestamp,
  };
}