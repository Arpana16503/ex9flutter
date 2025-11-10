import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // Sign in anonymously so read/update operations allowed by rules that check request.auth
  try {
    await FirebaseAuth.instance.signInAnonymously();
  } catch (e) {
    debugPrint('Anonymous sign-in failed: $e');
  }

  runApp(const BookUpdateApp());
}

class BookUpdateApp extends StatelessWidget {
  const BookUpdateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Update Book Copies',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const BookUpdateScreen(),
    );
  }
}

class BookUpdateScreen extends StatefulWidget {
  const BookUpdateScreen({super.key});

  @override
  State<BookUpdateScreen> createState() => _BookUpdateScreenState();
}

class _BookUpdateScreenState extends State<BookUpdateScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _copiesController = TextEditingController();
  final CollectionReference<Map<String, dynamic>> books =
      FirebaseFirestore.instance.collection('books');

  bool searching = false;
  String message = '';
  List<QueryDocumentSnapshot<Map<String, dynamic>>> found = [];
  String? selectedDocId; // which doc is selected for update

  // Search exact title
  Future<void> searchByTitle() async {
    final q = _searchController.text.trim();
    setState(() {
      searching = true;
      message = '';
      found = [];
      _copiesController.text = '';
      selectedDocId = null;
    });

    if (q.isEmpty) {
      setState(() {
        searching = false;
        message = 'Please enter a title to search';
      });
      return;
    }

    try {
      final snap = await books.where('title', isEqualTo: q).get();
      setState(() {
        searching = false;
        found = snap.docs;
        if (found.isEmpty) message = 'Book not found';
      });
    } catch (e) {
      setState(() {
        searching = false;
        message = 'Search failed: $e';
      });
    }
  }

  // Update the copies for the selected document id
  Future<void> updateCopies() async {
    if (selectedDocId == null) {
      setState(() => message = 'Please tap a searched item to select it before updating');
      return;
    }

    final newText = _copiesController.text.trim();
    final newCopies = int.tryParse(newText);
    if (newCopies == null || newCopies < 0) {
      setState(() => message = 'Enter a valid non-negative integer for copies');
      return;
    }

    try {
      final docRef = books.doc(selectedDocId);
      await docRef.update({'copies': newCopies});

      // Re-run search to refresh UI with updated data
      await searchByTitle();

      setState(() {
        message = 'Updated successfully';
      });
    } catch (e) {
      setState(() => message = 'Update failed: $e');
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _copiesController.dispose();
    super.dispose();
  }

  Widget _buildFoundTile(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final title = (data['title'] ?? 'Unknown') as String;
    final author = (data['author'] ?? 'Unknown') as String;
    final copies = (data['copies'] ?? 0) as num;

    final isSelected = selectedDocId == doc.id;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      color: isSelected ? Colors.blue[50] : null, // highlight selected
      child: ListTile(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('Author: $author'),
        trailing: copies == 0
            ? const Text('Not Available – All Copies Issued', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))
            : Text('Copies: $copies', style: const TextStyle(color: Colors.green)),
        onTap: () {
          // When tapped, populate the copies TextField with the current value so user can edit
          _copiesController.text = copies.toString();
          setState(() {
            selectedDocId = doc.id; // select this doc
            message = 'Selected "$title" — change copies and press Update';
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Update Book Copies'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              decoration: const InputDecoration(labelText: 'Enter book title to search', border: OutlineInputBorder()),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => searchByTitle(),
            ),
            const SizedBox(height: 10),
            Row(children: [
              ElevatedButton(
                onPressed: searching ? null : searchByTitle,
                child: searching ? const SizedBox(width:16, height:16, child: CircularProgressIndicator(strokeWidth:2)) : const Text('Search'),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: () {
                  _searchController.clear();
                  _copiesController.clear();
                  setState(() { found = []; message = ''; selectedDocId = null; });
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.grey),
                child: const Text('Clear'),
              ),
            ]),
            const SizedBox(height: 14),
            // Copies input (for update)
            TextField(
              controller: _copiesController,
              decoration: const InputDecoration(labelText: 'Updated Number of Copies', border: OutlineInputBorder()),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: found.isEmpty ? null : updateCopies,
              child: const Text('Update'),
            ),
            const SizedBox(height: 12),
            if (message.isNotEmpty) Text(message, style: const TextStyle(color: Colors.blue)),
            const SizedBox(height: 8),
            if (found.isNotEmpty)
              Expanded(
                child: ListView(
                  children: found.map(_buildFoundTile).toList(),
                ),
              ),
            if (found.isEmpty && message.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text('Search an existing book title, tap the result to edit copies, then press Update. Do not add new books.'),
              ),
          ],
        ),
      ),
    );
  }
}
