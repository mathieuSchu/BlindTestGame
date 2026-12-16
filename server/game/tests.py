import json
from django.test import TestCase
from .models import Game, Pack, Question

class RoundGameTests(TestCase):
    def setUp(self):
        self.packs = []
        for name in ['Pop', 'Films', 'Quiz', 'Sport', 'Musique']:
            pack = Pack.objects.create(name=name)
            self.packs.append(pack)
            for position in range(2):
                Question.objects.create(pack=pack, position=position, text=f'{name} {position}', answers=['Bonne', 'Mauvaise'])
    def post_json(self, url, data):
        return self.client.post(url, data=json.dumps(data), content_type='application/json')
    def create_game(self, **overrides):
        data = {'packs': [p.id for p in self.packs], 'round_count': 3, 'question_count': 1}
        data.update(overrides)
        return self.post_json('/api/create/', data)
    def test_invalid_configuration(self):
        for change in [{'packs': []}, {'round_count': 6}, {'question_count': 0}, {'packs': [9999]}]:
            self.assertEqual(self.create_game(**change).status_code, 400)
    def test_roulette_game_and_fairness(self):
        host = self.create_game().json()
        alice = self.post_json('/api/join/', {'code': host['code'], 'name': 'Alice'}).json()
        bob = self.post_json('/api/join/', {'code': host['code'], 'name': 'Bob'}).json()
        chosen_players = []
        played_names = []
        for index in range(3):
            self.assertEqual(self.post_json('/api/control/', {**host, 'action': 'next'}).status_code, 200)
            state = self.client.get('/api/state/', alice).json()
            selected = alice if state['roulette']['is_player'] else bob
            other = bob if selected == alice else alice
            chosen_players.append(selected['token'])
            self.assertEqual(state['phase'], 'roulette_spin')
            self.assertEqual(self.post_json('/api/roulette/', {**other, 'action': 'spin'}).status_code, 403)
            self.assertEqual(self.post_json('/api/roulette/', {**selected, 'action': 'spin'}).status_code, 200)
            state = self.client.get('/api/state/', selected).json()
            self.assertEqual(len(state['roulette']['options']), 4 if index < 2 else 3)
            self.assertEqual(self.post_json('/api/roulette/', {**other, 'action': 'choose', 'choice': 'mystery'}).status_code, 403)
            self.assertEqual(self.post_json('/api/roulette/', {**selected, 'action': 'choose', 'choice': 'mystery'}).status_code, 200)
            state = self.client.get('/api/state/', selected).json()
            played_names.append(state['round']['name'])
            self.assertEqual(state['round']['number'], index + 1)
            self.assertEqual(self.post_json('/api/control/', {**host, 'action': 'reveal'}).status_code, 200)
        self.assertNotEqual(chosen_players[0], chosen_players[1])
        self.assertEqual(len(set(played_names)), 3)
        self.post_json('/api/control/', {**host, 'action': 'next'})
        self.assertEqual(self.client.get('/api/state/', host).json()['phase'], 'finished')
    def test_requires_player_and_legacy_game(self):
        host = self.create_game().json()
        self.assertEqual(self.post_json('/api/control/', {**host, 'action': 'next'}).status_code, 400)
        game = Game.objects.create(code='LEGACY', pack=self.packs[0])
        self.assertEqual(self.post_json('/api/control/', {'code': game.code, 'token': game.host_token, 'action': 'next'}).status_code, 200)

    def test_test_mode_and_embedded_pages(self):
        response = self.client.get('/test/')
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'Joueur test')
        self.assertContains(response, 'Pop')
        for url in ['/master/', '/play/']:
            response = self.client.get(url)
            self.assertEqual(response.status_code, 200)
            self.assertEqual(response['X-Frame-Options'], 'SAMEORIGIN')
