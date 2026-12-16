from django.db import migrations, models
import django.db.models.deletion
import game.models

class Migration(migrations.Migration):
    initial = True
    dependencies = []
    operations = [
        migrations.CreateModel(name='Pack', fields=[('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')), ('name', models.CharField(max_length=200, unique=True))]),
        migrations.CreateModel(name='Question', fields=[('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')), ('position', models.PositiveIntegerField()), ('text', models.TextField()), ('answers', models.JSONField(default=list, help_text='Liste des réponses ; la première est la bonne.')), ('audio', models.FileField(blank=True, upload_to='audio/')), ('video', models.FileField(blank=True, upload_to='video/')), ('image', models.FileField(blank=True, upload_to='image/')), ('pack', models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name='questions', to='game.pack'))], options={'ordering': ['position', 'id']}),
        migrations.CreateModel(name='Game', fields=[('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')), ('code', models.CharField(max_length=8, unique=True)), ('host_token', models.CharField(default=game.models.token, max_length=100)), ('question_index', models.IntegerField(default=-1)), ('phase', models.CharField(default='lobby', max_length=16)), ('order', models.JSONField(default=list)), ('created', models.DateTimeField(auto_now_add=True)), ('pack', models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, to='game.pack'))]),
        migrations.CreateModel(name='Player', fields=[('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')), ('name', models.CharField(max_length=40)), ('token', models.CharField(default=game.models.token, max_length=100, unique=True)), ('score', models.IntegerField(default=0)), ('game', models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name='players', to='game.game'))]),
        migrations.CreateModel(name='Submission', fields=[('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')), ('question_index', models.IntegerField()), ('answer', models.IntegerField()), ('game', models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, to='game.game')), ('player', models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, to='game.player'))]),
        migrations.AddConstraint(model_name='question', constraint=models.UniqueConstraint(fields=('pack', 'position'), name='unique_pack_position')),
        migrations.AddConstraint(model_name='submission', constraint=models.UniqueConstraint(fields=('player', 'question_index'), name='one_answer_per_question')),
    ]
