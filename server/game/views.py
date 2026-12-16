import json, random, secrets, string
from django.db import transaction, IntegrityError
from django.http import JsonResponse
from django.shortcuts import render
from django.views.decorators.http import require_POST, require_GET
from django.views.decorators.clickjacking import xframe_options_sameorigin
from .models import Pack, Question, Game, Player, Submission

def payload(request):
    try: return json.loads(request.body)
    except (ValueError, UnicodeDecodeError): return {}
def error(message, status=400): return JsonResponse({'error': message}, status=status)
def index(request): return render(request, 'game/index.html')
@xframe_options_sameorigin
def master(request): return render(request, 'game/master.html', {'packs': Pack.objects.all().order_by('name')})
@xframe_options_sameorigin
def play(request): return render(request, 'game/play.html')
def test_mode(request): return render(request, 'game/test_mode.html', {'packs': Pack.objects.filter(questions__isnull=False).distinct().order_by('name')})
def get_game(data): return Game.objects.filter(code=str(data.get('code', '')).upper()).first()
def authorized_host(game, data): return secrets.compare_digest(game.host_token, str(data.get('token', '')))
def game_rounds(game):
    # Games created before rounds were introduced keep their original question order.
    return game.rounds if game.roulette is not None else game.rounds or [{'name': game.pack.name, 'questions': list(game.pack.questions.values_list('id', flat=True))}]

def question_list(game):
    return [(round_index, question_index, question_id)
            for round_index, round_data in enumerate(game_rounds(game))
            for question_index, question_id in enumerate(round_data['questions'])]

def current_question(game):
    questions = question_list(game)
    if game.phase == 'finished' or not 0 <= game.question_index < len(questions): return None
    return Question.objects.filter(pk=questions[game.question_index][2]).first()

@require_POST
def create(request):
    data = payload(request)
    pack_ids = data.get('packs')
    count = data.get('round_count')
    question_count = data.get('question_count')
    if not isinstance(pack_ids, list) or not pack_ids or any(type(i) is not int or i <= 0 for i in pack_ids) or len(set(pack_ids)) != len(pack_ids):
        return error('Sélectionnez au moins une collection valide.')
    if type(count) is not int or not 1 <= count <= len(pack_ids):
        return error('Le nombre de manches doit être compris entre 1 et le nombre de collections activées.')
    if type(question_count) is not int or not 1 <= question_count <= 100:
        return error('Le nombre de questions doit être compris entre 1 et 100.')
    packs = list(Pack.objects.filter(pk__in=pack_ids).order_by('name'))
    if len(packs) != len(pack_ids) or any(not pack.questions.exists() for pack in packs):
        return error('Une collection sélectionnée est vide ou introuvable.')
    for _ in range(20):
        code = ''.join(secrets.choice(string.ascii_uppercase + string.digits) for _ in range(6))
        if not Game.objects.filter(code=code).exists():
            game = Game.objects.create(code=code, pack=packs[0], roulette={'remaining': [p.id for p in packs], 'round_count': count, 'question_count': question_count})
            return JsonResponse({'code': code, 'token': game.host_token})
    return error('Impossible de créer la partie.', 500)

@require_POST
def join(request):
    data = payload(request); game = get_game(data)
    name = str(data.get('name', '')).strip()
    if not game or game.phase == 'finished': return error('Partie introuvable ou terminée.')
    if not name or len(name) > 40: return error('Saisissez un prénom de 1 à 40 caractères.')
    if game.players.filter(name__iexact=name).exists(): return error('Ce prénom est déjà utilisé dans cette partie.')
    player = Player.objects.create(game=game, name=name)
    return JsonResponse({'token': player.token, 'code': game.code})

@require_GET
def state(request):
    game = get_game(request.GET)
    if not game: return error('Partie introuvable.', 404)
    token = request.GET.get('token', '')
    host = authorized_host(game, request.GET)
    player = game.players.filter(token=token).first() if not host else None
    if not host and not player: return error('Accès refusé.', 403)
    q = current_question(game)
    rounds = game_rounds(game)
    questions = question_list(game)
    result = {'code': game.code, 'phase': game.phase, 'index': game.question_index, 'total': len(questions), 'round_total': game.roulette['round_count'] if game.roulette is not None else len(rounds), 'rounds_played': len(rounds), 'players': list(game.players.order_by('-score', 'name').values('name', 'score')), 'question': None}
    if game.phase in ('roulette_spin', 'roulette_choice') and game.roulette is not None:
        selected = game.players.filter(pk=game.roulette.get('player')).first()
        result['roulette'] = {'player': selected.name if selected else '', 'is_player': bool(player and selected and player.pk == selected.pk), 'options': []}
        if game.phase == 'roulette_choice':
            visible = game.roulette['visible']
            names = dict(Pack.objects.filter(pk__in=visible).values_list('pk', 'name'))
            result['roulette']['options'] = [{'id': pk, 'name': names.get(pk, 'Collection indisponible')} for pk in visible] + [{'id': 'mystery', 'name': 'Collection surprise'}]
    if q and game.phase in ('question', 'reveal'):
        round_index, local_index, _ = questions[game.question_index]
        result['round'] = {'number': round_index + 1, 'name': rounds[round_index]['name'], 'question': local_index + 1, 'total': len(rounds[round_index]['questions'])}
        result['question'] = {'text': q.text, 'answers': [q.answers[i] for i in game.order], 'audio': q.audio.url if q.audio else '', 'video': q.video.url if q.video else '', 'image': q.image.url if q.image else ''}
        if game.phase == 'reveal': result['question']['correct'] = game.order.index(0)
        result['answered'] = Submission.objects.filter(game=game, question_index=game.question_index).count()
        if player: result['submitted'] = Submission.objects.filter(player=player, question_index=game.question_index).exists()
    return JsonResponse(result)

@require_POST
def control(request):
    data = payload(request)
    with transaction.atomic():
        game = Game.objects.select_for_update().filter(code=str(data.get('code', '')).upper()).first()
        if not game or not authorized_host(game, data): return error('Accès refusé.', 403)
        action = data.get('action')
        if action == 'next' and game.phase in ('lobby', 'reveal') and game.roulette is not None:
            if game.phase == 'lobby' or game.question_index + 1 >= len(question_list(game)):
                if len(game.rounds) >= game.roulette['round_count']:
                    game.phase = 'finished'
                else:
                    players = list(game.players.all())
                    if not players: return error('Au moins un joueur doit rejoindre la partie.')
                    counts = {p.pk: sum(r.get('player') == p.pk for r in game.rounds) for p in players}
                    minimum = min(counts.values())
                    game.roulette['player'] = random.choice([p.pk for p in players if counts[p.pk] == minimum])
                    game.phase = 'roulette_spin'
            else:
                game.question_index += 1
                q = current_question(game)
                game.order = list(range(len(q.answers))); random.shuffle(game.order)
                game.phase = 'question'
        elif action == 'next' and game.phase in ('lobby', 'reveal'):
            game.question_index += 1
            if game.question_index >= len(question_list(game)): game.phase = 'finished'
            else:
                q = current_question(game)
                game.order = list(range(len(q.answers))); random.shuffle(game.order)
                game.phase = 'question'
        elif action == 'reveal' and game.phase == 'question': game.phase = 'reveal'
        else: return error('Action impossible dans cet état.')
        game.save()
    return JsonResponse({'ok': True})

@require_POST
def roulette(request):
    data = payload(request)
    with transaction.atomic():
        game = Game.objects.select_for_update().filter(code=str(data.get('code', '')).upper()).first()
        if not game or game.roulette is None: return error('Partie introuvable.', 404)
        player = game.players.filter(token=data.get('token', '')).first()
        if not player or player.pk != game.roulette.get('player'): return error('Seul le joueur désigné peut choisir.', 403)
        action = data.get('action')
        if action == 'spin' and game.phase == 'roulette_spin':
            remaining = game.roulette['remaining']
            # Reserve at least one unseen collection for the surprise choice.
            game.roulette['visible'] = random.sample(remaining, min(3, len(remaining) - 1))
            game.phase = 'roulette_choice'
        elif action == 'choose' and game.phase == 'roulette_choice':
            visible = game.roulette['visible']
            choice = data.get('choice')
            if choice == 'mystery':
                available = [pk for pk in game.roulette['remaining'] if pk not in visible]
                choice = random.choice(available)
            elif type(choice) is not int or choice not in visible:
                return error('Choix invalide.')
            pack = Pack.objects.filter(pk=choice).first()
            if not pack: return error('Cette collection n’est plus disponible.')
            ids = list(pack.questions.values_list('id', flat=True))
            if not ids: return error('Cette collection ne contient plus de questions.')
            game.rounds.append({'name': pack.name, 'questions': random.sample(ids, min(len(ids), game.roulette['question_count'])), 'player': player.pk})
            game.roulette['remaining'].remove(choice)
            game.question_index += 1
            game.phase = 'question'
            q = current_question(game)
            game.order = list(range(len(q.answers))); random.shuffle(game.order)
        else: return error('Action impossible dans cet état.')
        game.save()
    return JsonResponse({'ok': True})

@require_POST
def answer(request):
    data = payload(request)
    with transaction.atomic():
        game = Game.objects.select_for_update().filter(code=str(data.get('code', '')).upper()).first()
        if not game: return error('Partie introuvable.', 404)
        player = game.players.filter(token=data.get('token', '')).first()
        if not player: return error('Accès refusé.', 403)
        if game.phase != 'question' or data.get('index') != game.question_index: return error('Cette question est terminée.')
        choice = data.get('answer')
        if type(choice) is not int or choice < 0 or choice >= len(game.order): return error('Réponse invalide.')
        try: Submission.objects.create(game=game, player=player, question_index=game.question_index, answer=choice)
        except IntegrityError: return error('Vous avez déjà répondu.')
        if game.order[choice] == 0:
            player.score += 1; player.save(update_fields=['score'])
    return JsonResponse({'ok': True})
