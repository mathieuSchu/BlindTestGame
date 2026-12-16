import json, shutil
from pathlib import Path
from django.conf import settings
from django.core.management.base import BaseCommand
from game.models import Pack, Question

class Command(BaseCommand):
    help = 'Importe les fichiers JSON Godot une seule fois par collection.'
    def handle(self, *args, **kwargs):
        source = Path('/source-questions')
        for file in sorted(source.glob('*.json')):
            if file.stem.startswith('template') or Pack.objects.filter(name=file.stem).exists(): continue
            try:
                data = json.loads(file.read_text(encoding='utf-8-sig'))
                entries = data['questions']
                if not entries: continue
                pack = Pack.objects.create(name=file.stem)
                for i, entry in enumerate(entries):
                    info = entry['question']
                    answers = entry['answer'] if isinstance(entry['answer'], list) else [entry['answer']]
                    # Blind tests: use answers from the same collection as distractors.
                    if len(answers) == 1:
                        alternatives = [e['answer'] for e in entries if isinstance(e.get('answer'), str) and e['answer'] != answers[0]]
                        answers += list(dict.fromkeys(alternatives))[:3]
                    q = Question(pack=pack, position=i, text=info.get('text', ''), answers=answers)
                    for kind in ('audio', 'image', 'video'):
                        name = info.get(kind, '')
                        src = source / kind / Path(name).name
                        if name and src.is_file():
                            dest = settings.MEDIA_ROOT / kind / src.name
                            dest.parent.mkdir(parents=True, exist_ok=True)
                            if not dest.exists(): shutil.copy2(src, dest)
                            setattr(q, kind, kind + '/' + src.name)
                    q.save()
                self.stdout.write('Importé : ' + file.name)
            except (ValueError, KeyError, TypeError) as exc:
                if 'pack' in locals() and pack.name == file.stem: pack.delete()
                self.stderr.write('Import impossible : %s (%s)' % (file.name, exc))
