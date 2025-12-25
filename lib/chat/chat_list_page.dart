import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'chat_page.dart';

class ChatListPage extends StatelessWidget {
  const ChatListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return const Scaffold(body: Center(child: Text("Vui lòng đăng nhập")));

    return Scaffold(
      appBar: AppBar(
        title: const Text("Tin nhắn", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
      ),
      body: StreamBuilder<QuerySnapshot>(
        // SỬA TẠI ĐÂY: Sử dụng Filter.or để lấy cả tin nhắn mình gửi và mình nhận
        stream: FirebaseFirestore.instance
            .collection('chats')
            .where(Filter.or(
              Filter('ownerId', isEqualTo: currentUser.uid),
              Filter('renterId', isEqualTo: currentUser.uid),
            ))
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text("Lỗi phân quyền: ${snapshot.error}")); //
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          final chatDocs = snapshot.data!.docs;
          if (chatDocs.isEmpty) return const Center(child: Text("Chưa có cuộc trò chuyện nào"));

          return ListView.separated(
            itemCount: chatDocs.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final chatData = chatDocs[index].data() as Map<String, dynamic>;
              final chatId = chatDocs[index].id;
              
              // Xác định đối phương là ai để hiển thị tên (Landlord hoặc Renter)
              bool isOwner = chatData['ownerId'] == currentUser.uid;
              
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: isOwner ? Colors.orange.shade100 : Colors.indigo.shade100,
                  child: Icon(
                    isOwner ? Icons.person_search : Icons.home, 
                    color: isOwner ? Colors.orange : Colors.indigo
                  ),
                ),
                title: Text(
                  "Phòng: ${chatData['postTitle'] ?? chatData['postId']}", 
                  style: const TextStyle(fontWeight: FontWeight.bold)
                ),
                subtitle: Text(
                  chatData['lastMessage']?.isEmpty ?? true 
                      ? "Bắt đầu trò chuyện..." 
                      : chatData['lastMessage'],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: _buildTimeTag(chatData['updatedAt']),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatPage(
                        chatId: chatId,
                        ownerId: chatData['ownerId'],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildTimeTag(dynamic timestamp) {
    if (timestamp == null) return const SizedBox();
    DateTime date = (timestamp as Timestamp).toDate();
    return Text(
      DateFormat('HH:mm').format(date),
      style: const TextStyle(fontSize: 12, color: Colors.grey),
    );
  }
}