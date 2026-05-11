import os

files = [
    'lib/screens/student_dashboard.dart',
    'lib/screens/cr_dashboard.dart',
    'lib/screens/faculty_dashboard.dart',
    'lib/screens/mentor_dashboard.dart',
    'lib/screens/teacher_cr_chat_screen.dart',
    'lib/widgets/cr_teacher_chat_options.dart',
    'lib/widgets/chat_screen_widget.dart',
    'lib/widgets/sam_app_shell.dart',
    'lib/widgets/pinned_items_tab.dart',
    'lib/widgets/editable_profile_tab.dart',
    'lib/widgets/file_viewer_tile.dart',
    'lib/screens/student_class_chat_screen.dart',
    'lib/screens/cr_teacher_chat_screen.dart',
]

# Map old colors -> new teal/navy palette
replacements = [
    ('0xFF4F46E5', '0xFF00A896'),  # indigo -> teal
    ('0xFF7C3AED', '0xFF00A896'),  # purple -> teal
    ('0xFF9333EA', '0xFF5CB85C'),  # violet -> green
    ('0xFF4C1D95', '0xFF007A6E'),  # dark purple -> dark teal
    ('0xFF2563EB', '0xFF00A896'),  # blue -> teal
    ('0xFF1E3A5F', '0xFF0D1B2A'),  # dark blue -> navy
]

for path in files:
    if not os.path.exists(path):
        print(f'SKIP (not found): {path}')
        continue
    with open(path, 'r', encoding='utf-8') as f:
        content = f.read()
    original = content
    for old, new in replacements:
        content = content.replace(old, new)
    if content != original:
        with open(path, 'w', encoding='utf-8') as f:
            f.write(content)
        print(f'UPDATED: {path}')
    else:
        print(f'no change: {path}')
