#include "Excitement.h"

#include <algorithm>
#include <functional>
#include <mutex>
#include <unordered_map>

#include "Actions.h"
#include "Core/Core.h"
#include "StimOverrides.h"

namespace Excitement
{
	namespace
	{
		struct State
		{
			SceneRegistry::Sex sex = SceneRegistry::Sex::kAny;
			float excitement = 0.0F;
			float base = 0.0F;      // per second from the actions, with speed (before multipliers)
			float ceiling = 0.0F;   // what the scene's actions allow
			float cooldown = 0.0F;  // decay grace left
			float multiplier = 1.0F;
			int   climaxes = 0;
			bool  stalled = false;        // the actor's own stall (OStim's ThreadActor::stallClimax)
			bool  threadStalled = false;  // their thread's (Thread::stallClimax), kept apart as OStim does
			bool  awaiting = false;       // at 100 while stalled: climaxes once nothing stalls them (OStim's awaitingOrgasm)
			bool  forced = false;         // Orgasm(..., ignoreStall): climaxes next tick, stalled or not
			bool  climaxing = false;  // reported by Tick, waiting for Climaxed
			int   logged = 0;         // last quarter logged
		};

		Config                                  g_config;
		std::mutex                              g_lock;
		std::unordered_map<std::uint32_t, State> g_states;

		float SexMult(SceneRegistry::Sex a_sex)
		{
			return a_sex == SceneRegistry::Sex::kFemale ? g_config.femaleMult : g_config.maleMult;
		}

		float Rate(const State& a_state)
		{
			return a_state.base * SexMult(a_state.sex) * a_state.multiplier;
		}

		State* Find(std::uint32_t a_id)
		{
			const auto it = g_states.find(a_id);
			return it != g_states.end() ? &it->second : nullptr;
		}
	}

	Config& Settings()
	{
		return g_config;
	}

	void Enter(const std::vector<std::uint32_t>& a_ids, const std::vector<SceneRegistry::Sex>& a_sexes,
		const SceneRegistry::Scene& a_scene, int a_speed)
	{
		const auto speeds = std::max<std::size_t>(a_scene.speeds.size(), 1);
		const float speedMod = 1.0F + static_cast<float>(std::clamp(a_speed, 0, static_cast<int>(speeds) - 1)) / static_cast<float>(speeds);

		// OStim's ActionAttributes::getStimulation(role, actor): an actor's
		// own stimulation for an action, if one is set (by their base).
		std::vector<std::uint32_t> bases;
		for (const auto id : a_ids) {
			bases.push_back(StimOverrides::BaseOf(id));
		}
		std::scoped_lock lock(g_lock);
		for (std::size_t role = 0; role < a_ids.size(); ++role) {
			auto& state = g_states[a_ids[role]];
			if (role < a_sexes.size()) {
				state.sex = a_sexes[role];
			}

			// Every side of every action this role is on: actor, target,
			// performer (masturbation is actor and target at once).
			std::vector<float> stimulations;
			float              ceiling = 0.0F;
			for (const auto& action : a_scene.actions) {
				auto take = [&](std::size_t a_role, const Actions::Side& a_side, int a_side_bit) {
					if (a_role != role) {
						return;
					}
					const auto& type = action.type->id;
					const float stim = StimOverrides::Stimulation(StimOverrides::Kind::kAction, a_side_bit, bases[role], type).value_or(a_side.stimulation);
					const float max = StimOverrides::MaxStimulation(StimOverrides::Kind::kAction, a_side_bit, bases[role], type).value_or(a_side.maxStimulation);
					if (stim != 0.0F) {
						stimulations.push_back(stim);
						ceiling = std::max(ceiling, max);
					}
				};
				take(action.actor, action.type->actor, StimOverrides::kActor);
				take(action.target, action.type->target, StimOverrides::kTarget);
				take(action.performer, action.type->performer, StimOverrides::kPerformer);
			}
			std::ranges::sort(stimulations, std::greater<>());
			float base = 0.0F;
			for (std::size_t i = 0; i < stimulations.size(); ++i) {
				base += i == 0 ? stimulations[i] : stimulations[i] * 0.1F;
			}
			state.base = base * speedMod;
			state.ceiling = std::min(ceiling, 100.0F);
			if (Core::g_settings.logDiagnostics) {
				REX::INFO("Excitement: {:08X} in \"{}\" speed {}: +{:.2f}/s up to {:.0f} (now {:.1f})",
					a_ids[role], a_scene.id, a_speed + 1, Rate(state), state.ceiling, state.excitement);
			}
		}
	}

	void Leave(const std::vector<std::uint32_t>& a_ids)
	{
		std::scoped_lock lock(g_lock);
		for (const auto id : a_ids) {
			g_states.erase(id);
		}
	}

	void Clear()
	{
		std::scoped_lock lock(g_lock);
		g_states.clear();
	}

	std::vector<std::uint32_t> Tick(float a_seconds)
	{
		std::vector<std::uint32_t> climaxing;
		if (!g_config.enabled) {
			return climaxing;
		}
		std::scoped_lock lock(g_lock);
		for (auto& [id, s] : g_states) {
			if (s.climaxing) {
				continue;
			}
			// OStim's loopClimax: a queued climax goes off once nothing stalls
			// it; its excitement stays at 100 meanwhile (loopExcitement skips).
			if (s.awaiting) {
				if (s.forced || !(s.stalled || s.threadStalled)) {
					s.awaiting = false;
					s.forced = false;
					s.climaxing = true;
					climaxing.push_back(id);
				}
				continue;
			}
			if (s.excitement > s.ceiling) {
				// Above what this scene gives: fall back after the grace.
				if (s.cooldown > 0.0F) {
					s.cooldown -= a_seconds;
				} else {
					s.excitement = std::max(s.excitement - g_config.decayRate * a_seconds, s.ceiling);
				}
			} else if (const float rate = Rate(s); rate > 0.0F) {
				s.excitement = std::min(s.excitement + rate * a_seconds, s.ceiling);
				s.cooldown = g_config.decayGrace;
			}
			// A log line every 25 points, to follow it without the HUD.
			if (const int step = static_cast<int>(s.excitement) / 25; step != s.logged) {
				s.logged = step;
				if (Core::g_settings.logDiagnostics) {
					REX::INFO("Excitement: {:08X} at {:.0f}", id, s.excitement);
				}
			}
			if (s.excitement >= 100.0F) {
				s.excitement = 100.0F;
				if (!s.stalled && !s.threadStalled) {
					s.climaxing = true;
					climaxing.push_back(id);
				} else {
					// OStim's orgasm: stalled at 100, the climax waits for them.
					s.awaiting = true;
					REX::INFO("Excitement: {:08X} at 100 but their climax is stalled{}: it waits", id, s.stalled ? "" : " (by their thread)");
				}
			}
		}
		return climaxing;
	}

	void Climaxed(std::uint32_t a_id, bool a_femaleRule)
	{
		std::scoped_lock lock(g_lock);
		const auto s = Find(a_id);
		if (!s) {
			return;
		}
		s->climaxing = false;
		++s->climaxes;
		// OStim's climaxInner: -3 (a moment before it rises again), or for
		// someone without a penis, or a woman without futaUseMaleExcitement,
		// the post-climax value.
		s->excitement = a_femaleRule ? std::min(g_config.postClimax * static_cast<float>(s->climaxes), g_config.postClimaxMax) : -3.0F;
		s->cooldown = g_config.decayGrace;
	}

	float Get(std::uint32_t a_id)
	{
		std::scoped_lock lock(g_lock);
		const auto s = Find(a_id);
		// Below 0 means "not in a scene" to 4Stim's callers (OStim reports
		// its -3 after a climax as it is; here it's 0).
		return s ? std::max(s->excitement, 0.0F) : -1.0F;
	}

	void Set(std::uint32_t a_id, float a_value)
	{
		std::scoped_lock lock(g_lock);
		if (const auto s = Find(a_id)) {
			s->excitement = std::clamp(a_value, 0.0F, 100.0F);
			s->cooldown = g_config.decayGrace;
		}
	}

	void Add(std::uint32_t a_id, float a_value, bool a_useMultiplier)
	{
		std::scoped_lock lock(g_lock);
		if (const auto s = Find(a_id)) {
			const float mult = a_useMultiplier ? SexMult(s->sex) * s->multiplier : 1.0F;
			s->excitement = std::clamp(s->excitement + a_value * mult, 0.0F, 100.0F);
			s->cooldown = g_config.decayGrace;
		}
	}

	int TimesClimaxed(std::uint32_t a_id)
	{
		std::scoped_lock lock(g_lock);
		const auto s = Find(a_id);
		return s ? s->climaxes : 0;
	}

	float Multiplier(std::uint32_t a_id)
	{
		std::scoped_lock lock(g_lock);
		const auto s = Find(a_id);
		return s ? s->multiplier : 1.0F;
	}

	void SetMultiplier(std::uint32_t a_id, float a_multiplier)
	{
		std::scoped_lock lock(g_lock);
		if (const auto s = Find(a_id)) {
			s->multiplier = std::max(a_multiplier, 0.0F);
		}
	}

	void SetStalled(std::uint32_t a_id, bool a_stalled)
	{
		std::scoped_lock lock(g_lock);
		if (const auto s = Find(a_id)) {
			s->stalled = a_stalled;
		}
	}

	void SetThreadStalled(std::uint32_t a_id, bool a_stalled)
	{
		std::scoped_lock lock(g_lock);
		if (const auto s = Find(a_id)) {
			s->threadStalled = a_stalled;
		}
	}

	bool IsStalled(std::uint32_t a_id, bool a_checkThread)
	{
		std::scoped_lock lock(g_lock);
		const auto s = Find(a_id);
		return s && (s->stalled || (a_checkThread && s->threadStalled));
	}

	void Orgasm(std::uint32_t a_id, bool a_ignoreStall)
	{
		std::scoped_lock lock(g_lock);
		const auto s = Find(a_id);
		if (!s || s->climaxing) {
			return;  // OStim's orgasm: not while a climax is already under way
		}
		s->excitement = 100.0F;
		s->awaiting = true;  // Tick climaxes them, now or once their stall ends
		s->forced = s->forced || a_ignoreStall;
	}

	float TimeUntilClimax(std::uint32_t a_id)
	{
		std::scoped_lock lock(g_lock);
		const auto s = Find(a_id);
		const float rate = s ? Rate(*s) : 0.0F;
		if (s && s->awaiting) {
			return 0.0F;  // OStim's setTimeUntilClimax(0) for a waiting climax
		}
		if (!s || s->ceiling < 100.0F || rate <= 0.0F || s->stalled || s->threadStalled) {
			return -1.0F;
		}
		return std::max(100.0F - s->excitement, 0.0F) / rate;
	}

	float Rate(std::uint32_t a_id)
	{
		std::scoped_lock lock(g_lock);
		const auto s = Find(a_id);
		return s ? Rate(*s) : 0.0F;
	}

	float BaseRate(std::uint32_t a_id)
	{
		std::scoped_lock lock(g_lock);
		const auto s = Find(a_id);
		return s ? s->base : 0.0F;
	}
}
