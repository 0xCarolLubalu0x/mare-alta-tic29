// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title Selo Comunidade — ERC-721 Soulbound
 * @notice NFT intransferível que registra cada ação comunitária validada.
 * @dev Soulbound: transferFrom sempre reverte — selos não podem ser negociados.
 * Cada token é único e carrega metadados completos da ação on-chain.
 * Autora: Caroline Lopes
 */
contract SeloComunidade is ERC721, Ownable {

    error TokenSoulbound();
    error EnderecoInvalido();
    error SeloInexistente();

    struct MetadadosSelo {
        string tipoAcao;
        string nucleo;
        uint256 dataValidacao;
        address validador;
    }

    uint256 private _proximoId;
    mapping(uint256 => MetadadosSelo) private _metadadosSelo;

    event SeloEmitido(
        address indexed participante,
        uint256 indexed tokenId,
        string tipoAcao,
        string nucleo,
        uint256 dataValidacao
    );

    constructor() ERC721("Selo Comunidade", "SELO") Ownable(msg.sender) {}

    /**
     * @notice Emite um Selo de reconhecimento para um participante.
     * @dev Usa _safeMint para garantir que o destinatário aceita ERC-721.
     */
    function emitirSelo(
        address participante,
        string calldata tipoAcao,
        string calldata nucleo
    ) external onlyOwner returns (uint256) {
        if (participante == address(0)) revert EnderecoInvalido();

        uint256 novoId = _proximoId++;
        _safeMint(participante, novoId);

        _metadadosSelo[novoId] = MetadadosSelo({
            tipoAcao: tipoAcao,
            nucleo: nucleo,
            dataValidacao: block.timestamp,
            validador: msg.sender
        });

        emit SeloEmitido(participante, novoId, tipoAcao, nucleo, block.timestamp);
        return novoId;
    }

    /**
     * @notice Consulta os metadados de um Selo pelo ID.
     */
    function consultarSelo(uint256 tokenId) external view returns (MetadadosSelo memory) {
        if (tokenId >= _proximoId) revert SeloInexistente();
        return _metadadosSelo[tokenId];
    }

    /**
     * @notice Retorna quantos selos um participante possui.
     */
    function selosDeParticipante(address participante) external view returns (uint256) {
        return balanceOf(participante);
    }

    /**
     * @dev Bloqueia transferências — implementação Soulbound.
     */
    function transferFrom(address, address, uint256) public pure override {
        revert TokenSoulbound();
    }
}