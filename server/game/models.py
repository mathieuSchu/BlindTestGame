import secrets
from django.db import models

class Pack(models.Model):
    name = models.CharField(max_length=200, unique=True)
    def __str__(self): return self.name

class Question(models.Model):
    pack = models.ForeignKey(Pack, related_name='questions', on_delete=models.CASCADE)
    position = models.PositiveIntegerField()
    text = models.TextField()
    answers = models.JSONField(default=list, help_text='Liste des réponses ; la première est la bonne.')
    audio = models.FileField(upload_to='audio/', blank=True)
    video = models.FileField(upload_to='video/', blank=True)
    image = models.FileField(upload_to='image/', blank=True)
    class Meta:
        ordering = ['position', 'id']
        constraints = [models.UniqueConstraint(fields=['pack', 'position'], name='unique_pack_position')]
    def __str__(self): return self.text

def token(): return secrets.token_urlsafe(24)
class Game(models.Model):
    code = models.CharField(max_length=8, unique=True)
    host_token = models.CharField(max_length=100, default=token)
    pack = models.ForeignKey(Pack, on_delete=models.PROTECT)
    question_index = models.IntegerField(default=-1)
    phase = models.CharField(max_length=16, default='lobby')
    order = models.JSONField(default=list)
    rounds = models.JSONField(default=list)
    roulette = models.JSONField(null=True, default=None)
    created = models.DateTimeField(auto_now_add=True)

class Player(models.Model):
    game = models.ForeignKey(Game, related_name='players', on_delete=models.CASCADE)
    name = models.CharField(max_length=40)
    token = models.CharField(max_length=100, default=token, unique=True)
    score = models.IntegerField(default=0)

class Submission(models.Model):
    game = models.ForeignKey(Game, on_delete=models.CASCADE)
    player = models.ForeignKey(Player, on_delete=models.CASCADE)
    question_index = models.IntegerField()
    answer = models.IntegerField()
    class Meta:
        constraints = [models.UniqueConstraint(fields=['player', 'question_index'], name='one_answer_per_question')]
