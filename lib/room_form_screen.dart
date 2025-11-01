import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'room_model.dart';

class RoomFormScreen extends StatefulWidget {
  final Room? room; // nếu null thì là thêm mới
  const RoomFormScreen({super.key, this.room});

  @override
  State<RoomFormScreen> createState() => _RoomFormScreenState();
}

class _RoomFormScreenState extends State<RoomFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _areaController = TextEditingController();
  String _status = "Còn trống";
  File? _imageFile;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.room != null) {
      _nameController.text = widget.room!.name;
      _priceController.text = widget.room!.price.toString();
      _areaController.text = widget.room!.area;
      _status = widget.room!.status;
    }
  }

  Future<void> _pickImage() async {
    final pickedFile = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() => _imageFile = File(pickedFile.path));
    }
  }

  Future<void> _saveRoom() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      String imageUrl = widget.room?.imageUrl ?? '';
      if (_imageFile != null) {
        final storageRef = FirebaseStorage.instance
            .ref()
            .child('room_images/${DateTime.now().millisecondsSinceEpoch}.jpg');
        await storageRef.putFile(_imageFile!);
        imageUrl = await storageRef.getDownloadURL();
      }

      final roomData = {
        'name': _nameController.text.trim(),
        'price': double.parse(_priceController.text.trim()),
        'area': _areaController.text.trim(),
        'imageUrl': imageUrl,
        'status': _status,
      };

      final rooms = FirebaseFirestore.instance.collection('rooms');

      if (widget.room == null) {
        await rooms.add(roomData);
      } else {
        await rooms.doc(widget.room!.id).update(roomData);
      }

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Lỗi: $e")));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.room == null ? "Thêm phòng" : "Sửa phòng"),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: "Tên phòng"),
                validator: (v) => v!.isEmpty ? "Nhập tên phòng" : null,
              ),
              TextFormField(
                controller: _priceController,
                decoration: const InputDecoration(labelText: "Giá phòng (VND)"),
                keyboardType: TextInputType.number,
                validator: (v) => v!.isEmpty ? "Nhập giá phòng" : null,
              ),
              TextFormField(
                controller: _areaController,
                decoration: const InputDecoration(labelText: "Diện tích"),
                validator: (v) => v!.isEmpty ? "Nhập diện tích" : null,
              ),
              DropdownButtonFormField<String>(
                value: _status,
                items: ["Còn trống", "Đã thuê"]
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (val) => setState(() => _status = val!),
                decoration: const InputDecoration(labelText: "Trạng thái"),
              ),
              const SizedBox(height: 10),
              _imageFile != null
                  ? Image.file(_imageFile!, height: 150, fit: BoxFit.cover)
                  : widget.room?.imageUrl != null && widget.room!.imageUrl.isNotEmpty
                  ? Image.network(widget.room!.imageUrl, height: 150)
                  : const SizedBox(),
              TextButton.icon(
                onPressed: _pickImage,
                icon: const Icon(Icons.image),
                label: const Text("Chọn ảnh"),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _isLoading ? null : _saveRoom,
                child: Text(_isLoading ? "Đang lưu..." : "Lưu"),
              )
            ],
          ),
        ),
      ),
    );
  }
}
