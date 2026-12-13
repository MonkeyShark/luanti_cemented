// Cemented
// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include "irrlichttypes_bloated.h"
#include <SColor.h>
#include <memory>
#include <string>

class Client;
struct ItemStack;
class LocalPlayer;
class WieldMeshSceneNode;

namespace scene {
	class ISceneManager;
	class IMeshSceneNode;
}

/*
	First-person hands: draws the player's two 3D arms and animates them, and
	the held item, with a Minecraft-style swing.

	Lives apart from Camera to keep the changes to engine files small.
*/
class CementedHands
{
public:
	/// @return nullptr if the game has no arm meshes, in which case the engine's
	///         default hand is used
	static std::unique_ptr<CementedHands> create(Client *client,
			scene::ISceneManager *wield_mgr);

	struct State {
		f32 swing = 0;        // swing progress, 0 <= x < 1
		s32 swing_button = -1; // 0 dig/punch, 1 place/use, -1 none
		f32 equip = 0;        // how far lowered for an item change, 0 <= x <= 1
		f32 reload = 1;       // tool reload, 1 when ready to punch
		v2f sway;             // arm inertia offset
		f32 bob = 0;          // view bobbing progress
		video::SColor light_color;
	};

	/// Called each frame after the engine posed the wield node, overrides its pose.
	void update(const State &state, LocalPlayer *player, WieldMeshSceneNode *wieldnode);

	void setHeldItem(const ItemStack &item);

private:
	CementedHands(Client *client, scene::IMeshSceneNode *right, scene::IMeshSceneNode *left);

	void updateSkin(LocalPlayer *player);

	Client *m_client;
	scene::IMeshSceneNode *m_right;
	scene::IMeshSceneNode *m_left;
	std::string m_skin;
	bool m_holding_item = false;
	bool m_holding_block = false;
};
