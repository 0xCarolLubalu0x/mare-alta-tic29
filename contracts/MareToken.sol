// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title Mare Token — ERC-20
 * @notice Token fungível interno do protocolo Maré Alta.
 * @dev Participantes acumulam MARE ao ter ações comunitárias validadas.
 * O saldo pode ser travado no MareStaking para ampliar peso de voto na DAO.
 * Autora: Caroline Lopes
 */
contract MareToken is ERC20, Ownable {

    error EnderecoInvalido();
    error QuantidadeInvalida();

    event RecompensaMintada(address indexed participante, uint256 quantidade);

    constructor() ERC20("Mare Token", "MARE") Ownable(msg.sender) {
        _mint(msg.sender, 1_000_000 * 10 ** decimals());
    }

    /**
     * @notice Minta MARE como recompensa por ação comunitária validada.
     * @dev Apenas o owner (coordenação ou contrato autorizado) pode mintar.
     */
    function mintRecompensa(address participante, uint256 quantidade) external onlyOwner {
        if (participante == address(0)) revert EnderecoInvalido();
        if (quantidade == 0) revert QuantidadeInvalida();
        _mint(participante, quantidade);
        emit RecompensaMintada(participante, quantidade);
    }

    /**
     * @notice Queima tokens de um endereço (com aprovação prévia).
     */
    function queimar(address de, uint256 quantidade) external onlyOwner {
        _burn(de, quantidade);
    }
}