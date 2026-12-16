from django.db import migrations, models

class Migration(migrations.Migration):
    dependencies = [('game', '0002_game_rounds')]
    operations = [migrations.AddField(model_name='game', name='roulette', field=models.JSONField(default=None, null=True))]
