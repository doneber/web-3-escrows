// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/*
 * Ejemplo simple de contrato Escrow
 * Flujo:
 * 1. Alice (el depositante) envía ETH al contrato para Bob.
 * 2. El dinero queda guardado (custodiado).
 * 3. Alice puede liberar los fondos hacia Bob.
 * 4. O puede cancelar antes de liberar y recuperar su dinero.
 */

contract SimpleEscrow {
    // Estructura que representa un depósito
    struct Deposit {
        address payable sender;   // Quien envía el dinero (Alice)
        address payable receiver; // Quien debe recibirlo (Bob)
        uint256 amount;           // Monto depositado
        bool released;            // Si ya fue liberado
        bool refunded;            // Si ya fue reembolsado
    }

    // Contador e índice de depósitos
    uint256 public depositCount;
    mapping(uint256 => Deposit) public deposits;

    // Eventos para seguir las transacciones desde la interfaz o Remix
    event Deposited(uint256 id, address sender, address receiver, uint256 amount);
    event Released(uint256 id, address receiver, uint256 amount);
    event Refunded(uint256 id, address sender, uint256 amount);

    /*
     * Función para crear un nuevo depósito
     * - Se debe enviar ETH junto con la transacción (msg.value)
     * - El monto queda en custodia dentro del contrato
     */
    function createDeposit(address payable _receiver) external payable returns (uint256) {
        require(msg.value > 0, "Debes enviar ETH");
        require(_receiver != address(0), "Direccion invalida");

        uint256 id = depositCount;

        deposits[id] = Deposit({
            sender: payable(msg.sender),
            receiver: _receiver,
            amount: msg.value,
            released: false,
            refunded: false
        });

        depositCount++;

        emit Deposited(id, msg.sender, _receiver, msg.value);
        return id;
    }

    /*
     * Libera el dinero hacia el receptor (solo el depositante puede hacerlo)
     */
    function release(uint256 _id) external {
        Deposit storage dep = deposits[_id];

        require(msg.sender == dep.sender, "Solo el depositante puede liberar");
        require(!dep.released, "Ya liberado");
        require(!dep.refunded, "Ya reembolsado");

        dep.released = true;

        // Transferencia segura usando "call"
        (bool ok, ) = dep.receiver.call{value: dep.amount}("");
        require(ok, "Fallo en transferencia");

        emit Released(_id, dep.receiver, dep.amount);
    }

    /*
     * Cancela el depósito y reembolsa el dinero (solo si no se libero)
     */
    function refund(uint256 _id) external {
        Deposit storage dep = deposits[_id];

        require(msg.sender == dep.sender, "Solo el depositante puede reembolsar");
        require(!dep.released, "Ya liberado");
        require(!dep.refunded, "Ya reembolsado");

        dep.refunded = true;

        (bool ok, ) = dep.sender.call{value: dep.amount}("");
        require(ok, "Fallo en reembolso");

        emit Refunded(_id, dep.sender, dep.amount);
    }

    /*
     * Permite ver los datos de un depósito
     */
    function getDeposit(uint256 _id) external view returns (
        address sender,
        address receiver,
        uint256 amount,
        bool released,
        bool refunded
    ) {
        Deposit memory dep = deposits[_id];
        return (dep.sender, dep.receiver, dep.amount, dep.released, dep.refunded);
    }

    // Permitir que el contrato reciba ETH directamente (no obligatorio)
    receive() external payable {}
}
