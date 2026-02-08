// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/Faucet.sol";

contract MockToken {
    mapping(address => uint256) public balanceOf;
    function mint(address to, uint256 a) external { balanceOf[to] += a; }
    function transfer(address to, uint256 a) external returns (bool) {
        require(balanceOf[msg.sender] >= a); balanceOf[msg.sender] -= a; balanceOf[to] += a; return true;
    }
}

contract FaucetTest is Test {
    Faucet faucet;
    MockToken token;
    address alice = makeAddr("alice");

    function setUp() public {
        vm.warp(10000);
        faucet = new Faucet(0.1 ether, 1 hours);
        vm.deal(address(faucet), 100 ether);
        token = new MockToken();
        token.mint(address(faucet), 10000e18);
        faucet.setTokenDrip(address(token), 100e18);
    }

    // ─── Constructor ─────────────────────────────────────────────────
    function test_constructor() public view { assertEq(faucet.dripAmount(), 0.1 ether); assertEq(faucet.cooldown(), 1 hours); }
    function test_constructor_zeroDrip() public { vm.expectRevert("zero drip"); new Faucet(0, 1 hours); }
    function test_constructor_shortCooldown() public { vm.expectRevert("cooldown too short"); new Faucet(0.1 ether, 30 seconds); }

    // ─── Drip ETH ────────────────────────────────────────────────────
    function test_drip() public {
        faucet.drip(alice);
        assertEq(alice.balance, 0.1 ether);
        assertEq(faucet.totalDrips(), 1);
    }

    function test_drip_zeroAddr() public { vm.expectRevert("zero address"); faucet.drip(address(0)); }

    function test_drip_cooldown() public {
        faucet.drip(alice);
        vm.expectRevert("cooldown active");
        faucet.drip(alice);
    }

    function test_drip_afterCooldown() public {
        faucet.drip(alice);
        vm.warp(block.timestamp + 1 hours);
        faucet.drip(alice);
        assertEq(alice.balance, 0.2 ether);
    }

    function test_drip_empty() public {
        Faucet empty = new Faucet(0.1 ether, 1 hours);
        vm.expectRevert("faucet empty");
        empty.drip(alice);
    }

    // ─── Drip Token ──────────────────────────────────────────────────
    function test_dripToken() public {
        faucet.dripToken(address(token), alice);
        assertEq(token.balanceOf(alice), 100e18);
    }

    function test_dripToken_zeroToken() public { vm.expectRevert("zero token"); faucet.dripToken(address(0), alice); }
    function test_dripToken_zeroAddr() public { vm.expectRevert("zero address"); faucet.dripToken(address(token), address(0)); }

    function test_dripToken_notConfigured() public {
        MockToken t2 = new MockToken();
        vm.expectRevert("token not configured");
        faucet.dripToken(address(t2), alice);
    }

    function test_dripToken_cooldown() public {
        faucet.dripToken(address(token), alice);
        vm.expectRevert("cooldown active");
        faucet.dripToken(address(token), alice);
    }

    // ─── Admin ───────────────────────────────────────────────────────
    function test_setDripAmount() public { faucet.setDripAmount(0.5 ether); assertEq(faucet.dripAmount(), 0.5 ether); }
    function test_setDripAmount_zero() public { vm.expectRevert("zero drip"); faucet.setDripAmount(0); }
    function test_setCooldown() public { faucet.setCooldown(2 hours); assertEq(faucet.cooldown(), 2 hours); }
    function test_setCooldown_short() public { vm.expectRevert("cooldown too short"); faucet.setCooldown(10 seconds); }

    function test_withdraw() public {
        uint256 bal = address(this).balance;
        faucet.withdraw(5 ether);
        assertEq(address(this).balance, bal + 5 ether);
    }
    function test_withdraw_insufficient() public { vm.expectRevert("insufficient"); faucet.withdraw(999 ether); }

    function test_fund() public {
        (bool ok,) = address(faucet).call{value: 1 ether}("");
        assertTrue(ok);
    }

    // ─── Views ───────────────────────────────────────────────────────
    function test_timeUntilDrip() public {
        assertEq(faucet.timeUntilDrip(alice), 0);
        faucet.drip(alice);
        assertTrue(faucet.timeUntilDrip(alice) > 0);
    }

    receive() external payable {}
}
