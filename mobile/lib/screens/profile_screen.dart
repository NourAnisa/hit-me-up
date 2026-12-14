import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/countries.dart';
import '../main.dart';
import '../services/api_client.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _displayName = TextEditingController();
  final _bio = TextEditingController();
  String _country = 'ID';
  String _gender = 'unspecified';
  String _mbti = '';
  String _loveStyle = '';
  String? _avatarUrl;
  int _heyCount = 0;
  int _otterCoins = 50;
  bool _notifications = true;
  bool _loading = true;
  bool _saving = false;
  bool _uploadingAvatar = false;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  static const _validGenders = {'unspecified', 'female', 'male', 'other'};
  static const _validMbtis = {
    '', 'ENFP', 'INFP', 'INFJ', 'ENFJ', 'ENTP', 'INTP', 'INTJ', 'ENTJ',
    'ISFP', 'ESFP', 'ISFJ', 'ESFJ', 'ISTP', 'ESTP', 'ISTJ', 'ESTJ',
  };

  Future<void> _load() async {
    try {
      final me = await apiClient.getMe();
      if (!mounted) return;
      final cc = (me['country_code']?.toString() ?? 'ID').trim().toUpperCase();
      final g = (me['gender']?.toString() ?? 'unspecified').trim().toLowerCase();
      final m = (me['mbti']?.toString() ?? '').trim().toUpperCase();
      setState(() {
        _displayName.text = me['display_name']?.toString() ?? me['username']?.toString() ?? '';
        _bio.text = me['bio']?.toString() ?? '';
        _country = kCountries.containsKey(cc) ? cc : 'ID';
        _gender = _validGenders.contains(g) ? g : 'unspecified';
        _mbti = _validMbtis.contains(m) ? m : '';
        _loveStyle = (me['love_style']?.toString() ?? '').trim();
        _avatarUrl = me['avatar_url']?.toString();
        _heyCount = (me['hey_count'] as int?) ?? 0;
        _otterCoins = (me['otter_coins'] as int?) ?? 50;
        _notifications = me['notifications_enabled'] != false;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickCountry() async {
    final searchCtrl = TextEditingController();
    final entries = kCountries.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = q.isEmpty
              ? entries
              : entries
                  .where((e) => e.value.toLowerCase().contains(q) || e.key.toLowerCase().contains(q))
                  .toList();
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.75,
            maxChildSize: 0.92,
            builder: (_, scrollCtrl) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: TextField(
                    controller: searchCtrl,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Cari negara (249 negara)...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setModalState(() {}),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollCtrl,
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final e = filtered[i];
                      return ListTile(
                        title: Text(e.value),
                        trailing: Text(e.key, style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                        selected: e.key == _country,
                        onTap: () => Navigator.pop(ctx, e.key),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      setState(() => _country = picked);
    }
  }

  Future<void> _uploadAvatar() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 512);
    if (picked == null) return;
    setState(() => _uploadingAvatar = true);
    try {
      final bytes = await picked.readAsBytes();
      final uid = Supabase.instance.client.auth.currentUser!.id;
      final path = '$uid/avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await Supabase.instance.client.storage.from('avatars').uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
          );
      final publicUrl = Supabase.instance.client.storage.from('avatars').getPublicUrl(path);
      await apiClient.updateMe({'avatar_url': publicUrl});
      if (mounted) {
        setState(() => _avatarUrl = publicUrl);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto profil berhasil diperbarui!')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal upload avatar: $e')));
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _openLoveQuizSheet() async {
    try {
      final quizData = await apiClient.getDailyQuiz();
      if (!mounted) return;
      final questions = (quizData['questions'] as List?) ?? [];
      final answers = <String, int>{};

      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setModalState) => DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.78,
            maxChildSize: 0.92,
            builder: (_, scrollCtrl) => ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Kuis Kepribadian Cinta',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: kHitMeUpNavy),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Jawab 3 pertanyaan singkat untuk mendapatkan lencana kepribadianmu!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const SizedBox(height: 16),
                ...questions.map((raw) {
                  final q = Map<String, dynamic>.from(raw as Map);
                  final qid = q['id'] as String;
                  final opts = List<String>.from(q['options'] as List);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(q['question'].toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                          ...opts.asMap().entries.map((e) {
                            final sel = answers[qid] == e.key;
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                sel ? Icons.radio_button_checked : Icons.radio_button_off,
                                color: sel ? kHitMeUpOrange : Colors.grey,
                              ),
                              title: Text(e.value),
                              onTap: () => setModalState(() => answers[qid] = e.key),
                            );
                          }),
                        ],
                      ),
                    ),
                  );
                }),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: kHitMeUpOrange),
                  onPressed: () async {
                    if (answers.length < questions.length) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('Jawab semua 3 pertanyaan dulu ya!')),
                      );
                      return;
                    }
                    final payload = answers.entries
                        .map((e) => {'question_id': e.key, 'answer_index': e.value})
                        .toList();
                    final res = await apiClient.submitDailyQuiz(payload);
                    if (mounted) {
                      setState(() => _loveStyle = res['love_style']?.toString() ?? '');
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('Simpan Kepribadian Cintaku'),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _claimDailyCheckin() async {
    try {
      final res = await apiClient.dailyCheckin();
      if (!mounted) return;
      final coins = (res['otter_coins'] as num?)?.toInt() ?? _otterCoins;
      setState(() => _otterCoins = coins);
      final claimed = res['claimed'] == true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            claimed
                ? '🎉 Daily Check-In berhasil! +25 Otter Coins (Total: $coins 🪙)'
                : 'Kamu sudah check-in hari ini! Total: $coins 🪙',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await apiClient.updateMe({
        'display_name': _displayName.text.trim(),
        'bio': _bio.text.trim(),
        'country_code': _country,
        'gender': _gender,
        'mbti': _mbti,
        'notifications_enabled': _notifications,
      });
      if (mounted) {
        setState(() => _editing = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profil berhasil disimpan!')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal simpan profil: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Account Permanently?'),
        content: const Text('All profile data, chats, and game scores will be permanently deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await apiClient.deleteMe();
    await Supabase.instance.client.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: kHitMeUpOrange));
    }

    final name = _displayName.text.isEmpty ? 'User' : _displayName.text;
    final status = _bio.text.isEmpty ? 'Shall we talk? :)' : _bio.text;

    return Container(
      color: const Color(0xFFF3F3F3),
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Iconic Hit Me Up Popularity Profile Card
          Card(
            color: Colors.white,
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            child: Column(
              children: [
                // Top row: Popularity ribbon + clickable EDIT button (never overlapped!)
                Padding(
                  padding: const EdgeInsets.only(top: 10, right: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: const BoxDecoration(
                          color: Color(0xFFC2185B),
                          borderRadius: BorderRadius.only(
                            topRight: Radius.circular(6),
                            bottomRight: Radius.circular(6),
                          ),
                        ),
                        child: Text(
                          _heyCount >= 100
                              ? 'MASTER'
                              : _heyCount >= 30
                                  ? 'EXPERT'
                                  : _heyCount >= 10
                                      ? 'POPULAR'
                                      : 'STARTER',
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: kHitMeUpOrange,
                          side: const BorderSide(color: kHitMeUpOrange),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        ),
                        onPressed: () => setState(() => _editing = !_editing),
                        icon: Icon(_editing ? Icons.close : Icons.edit, size: 15),
                        label: Text(_editing ? 'BATAL' : 'EDIT PROFIL', style: const TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: _uploadingAvatar ? null : _uploadAvatar,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: kHitMeUpOrange, width: 2.5),
                              ),
                              child: CircleAvatar(
                                radius: 42,
                                backgroundColor: kHitMeUpNavy,
                                backgroundImage: (_avatarUrl != null && _avatarUrl!.isNotEmpty)
                                    ? NetworkImage(_avatarUrl!)
                                    : null,
                                child: _uploadingAvatar
                                    ? const CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                                    : (_avatarUrl == null || _avatarUrl!.isEmpty)
                                        ? Text(
                                            name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 34,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          )
                                        : null,
                              ),
                            ),
                            Positioned(
                              right: -6,
                              bottom: -4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFC2185B),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Colors.white, width: 2),
                                ),
                                child: Text(
                                  '$_heyCount Hey!',
                                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                            Positioned(
                              left: -2,
                              bottom: -2,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: kHitMeUpOrange,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 2),
                                ),
                                child: const Icon(Icons.camera_alt, size: 14, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 6),
                      Text(status, style: const TextStyle(fontSize: 14, color: Colors.black54)),
                      const Divider(height: 28),
                      if (_editing) ...[
                        TextField(
                          controller: _displayName,
                          decoration: const InputDecoration(labelText: 'Display Name', border: OutlineInputBorder()),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _bio,
                          maxLines: 2,
                          decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
                        ),
                        const SizedBox(height: 10),
                        InkWell(
                          onTap: _pickCountry,
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Country (249 negara)',
                              border: OutlineInputBorder(),
                              suffixIcon: Icon(Icons.search),
                            ),
                            child: Text('${kCountries[_country] ?? _country} ($_country)'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: _gender,
                          decoration: const InputDecoration(labelText: 'Gender', border: OutlineInputBorder()),
                          items: const [
                            DropdownMenuItem(value: 'unspecified', child: Text('Not specified')),
                            DropdownMenuItem(value: 'female', child: Text('Female')),
                            DropdownMenuItem(value: 'male', child: Text('Male')),
                            DropdownMenuItem(value: 'other', child: Text('Other')),
                          ],
                          onChanged: (v) => setState(() => _gender = v ?? 'unspecified'),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: _mbti,
                          decoration: const InputDecoration(labelText: 'MBTI Personality', border: OutlineInputBorder()),
                          items: const [
                            DropdownMenuItem(value: '', child: Text('None')),
                            DropdownMenuItem(value: 'ENFP', child: Text('ENFP')),
                            DropdownMenuItem(value: 'INFP', child: Text('INFP')),
                            DropdownMenuItem(value: 'INFJ', child: Text('INFJ')),
                            DropdownMenuItem(value: 'ENFJ', child: Text('ENFJ')),
                            DropdownMenuItem(value: 'ENTP', child: Text('ENTP')),
                            DropdownMenuItem(value: 'INTP', child: Text('INTP')),
                            DropdownMenuItem(value: 'INTJ', child: Text('INTJ')),
                            DropdownMenuItem(value: 'ENTJ', child: Text('ENTJ')),
                            DropdownMenuItem(value: 'ISFP', child: Text('ISFP')),
                            DropdownMenuItem(value: 'ESFP', child: Text('ESFP')),
                            DropdownMenuItem(value: 'ISFJ', child: Text('ISFJ')),
                            DropdownMenuItem(value: 'ESFJ', child: Text('ESFJ')),
                            DropdownMenuItem(value: 'ISTP', child: Text('ISTP')),
                            DropdownMenuItem(value: 'ESTP', child: Text('ESTP')),
                            DropdownMenuItem(value: 'ISTJ', child: Text('ISTJ')),
                            DropdownMenuItem(value: 'ESTJ', child: Text('ESTJ')),
                          ],
                          onChanged: (v) => setState(() => _mbti = v ?? ''),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: kHitMeUpOrange),
                            onPressed: _saving ? null : _save,
                            child: _saving
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                  )
                                : const Text('Simpan Profil'),
                          ),
                        ),
                      ] else ...[
                        _InfoRow(label: 'Gender', value: _gender == 'unspecified' ? '-' : _gender.toUpperCase()),
                        const SizedBox(height: 10),
                        _InfoRow(label: 'MBTI', value: _mbti.isEmpty ? '-' : _mbti),
                        const SizedBox(height: 10),
                        _InfoRow(
                          label: 'Kepribadian',
                          value: _loveStyle.isEmpty ? 'Belum ikut kuis' : '✨ $_loveStyle',
                        ),
                        const SizedBox(height: 10),
                        _InfoRow(label: 'Country', value: '${kCountries[_country] ?? _country} ($_country)'),
                        const SizedBox(height: 10),
                        _InfoRow(label: 'Hey!', value: '$_heyCount Times'),
                        const SizedBox(height: 10),
                        _InfoRow(label: 'Otter Coins', value: '$_otterCoins 🪙'),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(backgroundColor: kHitMeUpNavy),
                                onPressed: _claimDailyCheckin,
                                icon: const Icon(Icons.card_giftcard, size: 17),
                                label: const Text('Check-In +25 🪙', style: TextStyle(fontSize: 12)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: kHitMeUpOrange,
                                  side: const BorderSide(color: kHitMeUpOrange),
                                ),
                                onPressed: _openLoveQuizSheet,
                                icon: const Icon(Icons.psychology, size: 17),
                                label: const Text('Kuis Cinta', style: TextStyle(fontSize: 12)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: Colors.white,
            elevation: 0,
            child: Column(
              children: [
                SwitchListTile(
                  value: _notifications,
                  activeThumbColor: kHitMeUpOrange,
                  onChanged: (v) {
                    setState(() => _notifications = v);
                    apiClient.updateMe({'notifications_enabled': v});
                  },
                  title: const Text('Push Notifications'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Sign Out'),
                  onTap: () => Supabase.instance.client.auth.signOut(),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_forever, color: Colors.red),
                  title: const Text('Delete Account Permanently', style: TextStyle(color: Colors.red)),
                  onTap: _deleteAccount,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 110, child: Text(label, style: const TextStyle(color: Colors.grey, fontSize: 14))),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500))),
      ],
    );
  }
}
